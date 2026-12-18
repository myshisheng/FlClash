# FlClash 链式代理可行性调查

## 结论

FlClash 与 Concord Rust core 都是公开源码，主仓库和 Concord 使用 GPL-3.0 系列许可证。当前代码已经支持 Clash/Mihomo 风格的 dialer-proxy；自定义配置页面也已经有 Dialer Proxy/拨号代理入口。

用户想要的路径可以表达为：机场节点的 dialer-proxy 指向前置 SOCKS5。也就是 FlClash 先通过 SOCKS5 连接机场节点服务器，再由机场节点访问目标站点。

## 代码证据

- README.md：声明 Concord core、代理组、规则路由、TUN，以及 GPL-3.0。
- concord/Cargo.toml：Concord workspace 的许可证为 GPL-3.0-or-later。
- lib/database/dialers.dart：按 profileId + proxyId 持久化自定义代理的拨号代理目标。
- lib/views/profiles/custom/dialers.dart：已有拨号代理选择页面，可选择本地代理或代理组，并做链路环检测。
- lib/models/custom_profile_issues.dart：appProxiesPayload() 在构建自定义配置时把选择结果写成节点上的 dialer-proxy，并删除会形成环的配置。
- lib/providers/actions/setup_profile.dart：自定义配置通过 appProxiesPayload() 生成运行时 proxies。
- concord/crates/group/src/tests/dialing.rs：内核测试覆盖节点通过命名节点或代理组拨号。
- concord/crates/proxy/tests/interop.rs：内核测试覆盖 SOCKS5 节点带 dialer-proxy 的互操作场景。
- lib/models/custom_profile_import.dart：订阅导入自定义配置时会移除原有 dialer-proxy，因为 FlClash 将拨号代理按 profile 单独保存。

## 当前边界

1. 现成 UI 主要服务于 ProfileType.custom。普通 URL/文件订阅使用 profile_base，不会自动接入 proxy_dialers 数据表。
2. 直接包含顶层 proxies 的订阅最容易接入；只通过 proxy-providers 提供节点的订阅，节点没有全部物化成 CustomProxy，逐节点绑定前置 SOCKS5 需要额外设计。
3. TCP 链路是首个稳定目标。机场节点若使用 QUIC、Hysteria、TUIC 等 UDP 传输，前置 SOCKS5 服务必须支持 UDP ASSOCIATE，并且目标节点要允许 UDP；否则会连接失败或降级。
4. DNS、订阅更新、健康检查等由核心单独处理，不能只验证网页能打开；需要单独确认 DNS 是否泄漏、节点探测是否走链路、订阅更新是否直连。

## 推荐实现顺序

- MVP：只改自定义配置流程，复用现有 CustomProxyDialersView；增加 SOCKS5 快速导入和选择机场节点/批量设置前置代理。
- 第二阶段：给普通订阅增加 profile 级 chain overlay，保存前置 SOCKS5 定义和目标节点稳定指纹，在生成完整 YAML 时注入 dialer-proxy；订阅刷新后重新匹配。
- 第三阶段：补齐 provider 节点绑定、UDP/QUIC 能力检测、DNS/健康检查链路状态展示。

## 一手来源

- https://github.com/concord-net/FlClash
- https://github.com/concord-net/concord
- https://github.com/concord-net/FlClash/blob/main/lib/models/custom_profile_issues.dart
- https://github.com/concord-net/FlClash/blob/main/lib/views/profiles/custom/dialers.dart
- https://github.com/concord-net/concord/blob/main/crates/group/src/tests/dialing.rs
