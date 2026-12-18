use std::io;
use std::sync::Arc;

use async_trait::async_trait;
use concord_common::{
    Address, BoxStream, CoreError, DialCx, Outbound, OutboundInfo, OutboundKind, PacketSession,
    Tasks, Underlay,
};
use concord_config::profile;

use super::{Client, Socks5Udp};
use crate::dgram::UdpRelay;

pub struct Socks5Exit {
    server: Address,
    client: Client,
    tasks: Tasks,
    name: Arc<str>,
}

impl Socks5Exit {
    pub fn new(endpoint: profile::Socks5Exit, tasks: Tasks) -> Self {
        Self {
            server: Address::new(&endpoint.server, endpoint.port),
            client: Client {
                username: endpoint.username,
                password: endpoint.password,
            },
            tasks,
            name: Arc::from("socks5-exit"),
        }
    }

    pub fn via(self: &Arc<Self>, leaf: Arc<dyn Outbound>) -> Arc<dyn Outbound> {
        match leaf.info().kind {
            OutboundKind::Direct
            | OutboundKind::Compatible
            | OutboundKind::Reject
            | OutboundKind::RejectDrop
            | OutboundKind::Pass
            | OutboundKind::PassRule
            | OutboundKind::Dns
            | OutboundKind::Rematch
            | OutboundKind::Tailscale => leaf,
            _ => Arc::new(Via {
                exit: self.clone(),
                leaf,
            }),
        }
    }
}

/// Hold the selected leaf, not its name: a provider refresh or another group
/// selection must not split the control and datagram legs of one association.
struct Via {
    exit: Arc<Socks5Exit>,
    leaf: Arc<dyn Outbound>,
}

#[async_trait]
impl Outbound for Via {
    fn info(&self) -> &OutboundInfo {
        self.leaf.info()
    }

    fn underlay(&self) -> Underlay<'_> {
        Underlay::Dialer
    }

    async fn connect(&self, cx: &DialCx<'_>, dst: &Address) -> io::Result<BoxStream> {
        let inner = cx.enter(&self.exit.name)?;
        let stream = self.leaf.connect(&inner, &self.exit.server).await?;
        self.exit.client.connect(stream, dst).await
    }

    async fn associate(
        &self,
        cx: &DialCx<'_>,
        _hint: &Address,
    ) -> io::Result<Arc<dyn PacketSession>> {
        if !self.info().udp {
            return Err(CoreError::UdpUnsupported(self.info().name.to_string()).into());
        }
        let inner = cx.enter(&self.exit.name)?;
        let control = self.leaf.connect(&inner, &self.exit.server).await?;
        let (relay, watch) = self
            .exit
            .client
            .associate(control, &inner, &self.exit.server, true, &self.exit.tasks)
            .await?;
        let session = self.leaf.associate(&inner, &Address::Socket(relay)).await?;
        Ok(Arc::new(UdpRelay::via(session, relay, Socks5Udp, watch)))
    }
}

#[cfg(test)]
mod tests {
    use std::time::Duration;

    use concord_common::{Initiator, PacketBuf, PacketSessionExt as _, recv_packet};
    use tokio::io::{AsyncReadExt, AsyncWriteExt};
    use tokio::net::{TcpListener, TcpStream, UdpSocket};
    use tokio::time::timeout;

    use super::*;
    use crate::addr_codec::SOCKS;
    use crate::builtin;
    use crate::testing::{outbound, test_env, test_tasks};

    fn exit() -> Arc<Socks5Exit> {
        Arc::new(Socks5Exit::new(
            profile::Socks5Exit {
                server: "exit.test".into(),
                port: 1080,
                username: "u".into(),
                password: "p".into(),
            },
            test_tasks(),
        ))
    }

    #[test]
    fn the_exit_leaves_builtin_policies_alone() {
        let exit = exit();
        for policy in [
            builtin::direct("DIRECT", test_tasks()),
            builtin::compatible(test_tasks()),
            builtin::reject(),
            builtin::reject_drop(),
            builtin::pass(),
            builtin::pass_rule(),
        ] {
            assert!(Arc::ptr_eq(&policy, &exit.via(policy.clone())));
        }
    }

    fn routed(listener: &TcpListener) -> Arc<dyn Outbound> {
        let leaf = outbound(&serde_json::json!({
            "name": "chosen", "type": "socks5", "server": "127.0.0.1",
            "port": listener.local_addr().unwrap().port(), "udp": true,
        }));
        let routed = exit().via(leaf.clone());
        assert!(std::ptr::eq(leaf.info(), routed.info()));
        assert_eq!(routed.underlay(), Underlay::Dialer);
        routed
    }

    async fn request(stream: &mut TcpStream, auth: bool, cmd: u8, dst: Address) {
        if auth {
            let mut greeting = [0; 4];
            stream.read_exact(&mut greeting).await.unwrap();
            assert_eq!(greeting, [5, 2, 0, 2]);
            stream.write_all(&[5, 2]).await.unwrap();
            let mut credentials = [0; 5];
            stream.read_exact(&mut credentials).await.unwrap();
            assert_eq!(credentials, [1, 1, b'u', 1, b'p']);
            stream.write_all(&[1, 0]).await.unwrap();
        } else {
            let mut greeting = [0; 3];
            stream.read_exact(&mut greeting).await.unwrap();
            assert_eq!(greeting, [5, 1, 0]);
            stream.write_all(&[5, 0]).await.unwrap();
        }
        let mut header = [0; 3];
        stream.read_exact(&mut header).await.unwrap();
        assert_eq!(header, [5, cmd, 0]);
        assert_eq!(SOCKS.read(stream).await.unwrap(), dst);
    }

    async fn reply(stream: &mut TcpStream, code: u8, addr: Address) {
        let mut wire = vec![5, code, 0];
        SOCKS.write(&addr, &mut wire).unwrap();
        stream.write_all(&wire).await.unwrap();
    }

    async fn first_hop(listener: &TcpListener) -> TcpStream {
        let (mut stream, _) = listener.accept().await.unwrap();
        request(&mut stream, false, 1, Address::new("exit.test", 1080)).await;
        reply(&mut stream, 0, Address::new("0.0.0.0", 0)).await;
        stream
    }

    #[tokio::test]
    async fn connect_uses_the_selected_hop_and_never_falls_back_after_a_refusal() {
        timeout(Duration::from_secs(10), async {
            let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
            let proxy = routed(&listener);
            let env = test_env();
            let cx = DialCx::new(&env, Initiator::Direct, None);
            let dst = Address::new("target.test", 443);
            for code in [0, 5] {
                let serve = async {
                    let mut stream = first_hop(&listener).await;
                    request(&mut stream, true, 1, dst.clone()).await;
                    reply(&mut stream, code, Address::new("0.0.0.0", 0)).await;
                    if code == 0 {
                        stream.write_all(b"ok").await.unwrap();
                    }
                };
                let (result, ()) = tokio::join!(proxy.connect(&cx, &dst), serve);
                if code == 0 {
                    let mut data = [0; 2];
                    result.unwrap().read_exact(&mut data).await.unwrap();
                    assert_eq!(&data, b"ok");
                } else {
                    let err = result.err().unwrap();
                    assert!(matches!(
                        CoreError::of(&err),
                        Some(CoreError::TargetRefused(_))
                    ));
                }
            }
        })
        .await
        .unwrap();
    }

    #[tokio::test]
    #[allow(clippy::disallowed_methods, reason = "a loopback relay")]
    async fn udp_control_and_nested_datagrams_both_use_the_selected_hop() {
        timeout(Duration::from_secs(10), async {
            let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
            let relay = UdpSocket::bind("127.0.0.1:0").await.unwrap();
            let proxy = routed(&listener);
            let env = test_env();
            let cx = DialCx::new(&env, Initiator::Direct, None);
            let dst = Address::new("203.0.113.9", 53);
            let serve = async {
                let mut control = first_hop(&listener).await;
                request(&mut control, true, 3, Address::new("0.0.0.0", 0)).await;
                reply(&mut control, 0, Address::new("127.0.0.2", 8080)).await;
                let (mut carrier, _) = listener.accept().await.unwrap();
                request(&mut carrier, false, 3, Address::new("0.0.0.0", 0)).await;
                reply(
                    &mut carrier,
                    0,
                    Address::Socket(relay.local_addr().unwrap()),
                )
                .await;
                (control, carrier)
            };
            let (result, _controls) = tokio::join!(proxy.associate(&cx, &dst), serve);
            let session = result.unwrap();
            let mut packet = PacketBuf::from_slice(b"ok");
            session.send(&mut packet, &dst).await.unwrap();
            let mut wire = [0; 64];
            let (n, from) = relay.recv_from(&mut wire).await.unwrap();
            assert_eq!(
                &wire[..n],
                &[
                    0, 0, 0, 1, 127, 0, 0, 2, 0x1f, 0x90, 0, 0, 0, 1, 203, 0, 113, 9, 0, 53, b'o',
                    b'k',
                ]
            );
            relay.send_to(&wire[..n], from).await.unwrap();
            let (packet, source) = recv_packet(&*session).await.unwrap();
            assert_eq!(packet.as_slice(), b"ok");
            assert_eq!(source, dst);
        })
        .await
        .unwrap();
    }
}
