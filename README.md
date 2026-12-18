<div align="center">

<img src="assets/images/icon.png" alt="FlClash" width="88">

# FlClash · Unofficial fork

**非官方二次修改版 · Windows x64 / Android ARM64**

**English** · [简体中文](README_zh_CN.md)

[Download this fork](#download) · [Release notes](https://github.com/myshisheng/FlClash/releases/tag/mod-0.9.6-fd95195) · [Build from source](#build-from-source)

</div>

This is an independent modification of [FlClash](https://github.com/concord-net/FlClash), the Concord-based proxy client
by [chen08209](https://github.com/chen08209) and contributors. **The FlClash team does not publish these builds.**

[Official project](https://github.com/concord-net/FlClash) · [Official downloads](https://github.com/concord-net/FlClash/releases) · [Official website](https://concord-net.github.io/FlClash/)

## Features

- **Shared SOCKS5 exits**: select one saved exit or turn it off on the dashboard, across all subscriptions.
- **Outbound IP details**: see the flag, country or region, and IP type using IPPure.
- **Concord core** with rule routing, proxy groups, latency tests, system proxy and TUN mode.
- **Profiles** from a subscription link or a file, with a built-in editor, override scripts, and custom rules,
  proxies and proxy groups.
- **Live views** of connections, requests, DNS queries and logs.
- **Material You design with Apple-style interaction**: dynamic color, light and dark themes, continuous corners,
  sheets that snap between heights, and layouts that adapt from phones to desktops, built on the
  [prism_ui](https://github.com/chen08209/prism_ui) component library.
- **Backup and restore** through WebDAV or a local file.
- **Platform touches**: a Quick Settings tile, per-app proxy and Android TV support on Android; a tray menu and
  global hotkeys on the desktop.
- **Open source and ad-free**, licensed under GPL-3.0.

## Download

[FlClash 0.9.6 · Unofficial pre-release](https://github.com/myshisheng/FlClash/releases/tag/mod-0.9.6-fd95195) is still a preview build even though the PRE badge is hidden.

| Platform | Download | Signing |
| --- | --- | --- |
| Windows x64 | [Installer (.exe)](https://github.com/myshisheng/FlClash/releases/download/mod-0.9.6-fd95195/FlClash-Unofficial-0.9.6-fd95195-windows-x64-setup.exe) | Unsigned |
| Android ARM64 | [APK](https://github.com/myshisheng/FlClash/releases/download/mod-0.9.6-fd95195/FlClash-Unofficial-0.9.6-fd95195-android-arm64.apk) | Debug certificate, package `com.follow.clash.dev` |

[SHA-256 checksums](https://github.com/myshisheng/FlClash/releases/download/mod-0.9.6-fd95195/SHA256SUMS) · [Matching source (fd95195)](https://github.com/myshisheng/FlClash/tree/fd951957163df4ae292b4371bf7e08e627d73438) · [All fork releases](https://github.com/myshisheng/FlClash/releases)

**Unattended desktop**

FlClash starts the core only after the disclaimer is accepted. Where nobody can click it, such as a container, set
`FLCLASH_ACCEPT_DISCLAIMER=1` in the app's environment to accept it on first launch.

## Usage

**Global SOCKS5 exit.** All nodes and profiles, including new subscriptions, share one list, selection and switch. Tap **SOCKS5 exit** on the dashboard and save a server and port. The first exit turns on automatically. Tap the card again to add more exits with **+** or select one by name. With the switch on, traffic goes through the selected proxy and then the chosen SOCKS5 exit. With it off, traffic exits at the proxy. Direct rules stay direct. Upgrading merges saved exits and keeps the active profile’s previous selection and switch state.

You can also manage exits under proxy chaining in the profile’s extension settings. If you customized the dashboard, use its editor to add the card.

**Outbound IP.** The dashboard first queries [IPPure](https://ippure.com/en/MyIP-Info-API) through the current route for the flag, country or region name, and residential or data center classification. Tap the flag to refresh or the IP for details. Purity is 100 minus the IPPure risk score, or unavailable if no score was supplied. Other sources act as a fallback.

**Import a profile from a link.** Opening a link in this form imports the subscription into FlClash. The `clashmeta://`
and `flclash://` schemes work the same way.

```text
clash://install-config?url=<URL-encoded subscription link>
```

**Automate on Android.** Tasker, MacroDroid and similar apps can start, stop or toggle the proxy by starting an
activity with one of these actions:

```text
com.follow.clash.action.START
com.follow.clash.action.STOP
com.follow.clash.action.TOGGLE
```

From a computer, the same works over adb:

```bash
adb shell am start -a com.follow.clash.action.TOGGLE
```

## Build from source

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 (release builds use 3.50.3),
[Go](https://go.dev/dl/) 1.27 and [Rust](https://rustup.rs/) installed through rustup. Each platform builds on its own
host, except Android, which builds anywhere.

```bash
git clone https://github.com/myshisheng/FlClash.git
cd FlClash
flutter pub get
dart tool/package.dart windows --arch amd64 --targets exe --out build/package/windows
dart tool/package.dart android --arch arm64 --out build/package/android
dart tool/package.dart merge build/package/windows build/package/android --out dist
```

On Windows these commands build the x64 installer and Android ARM64 APK with the Concord core, then collect both packages, their manifest and checksums in `dist/`.

| Platform | Also needed |
| --- | --- |
| Android | Android SDK with the NDK. Add `--arch arm64` to build a single ABI. |
| Windows | Visual Studio with Desktop development with C++ and [Inno Setup](https://jrsoftware.org/isinfo.php) 6 for the installer. |

Run `dart tool/package.dart --help` for the remaining options, such as `--targets` to build only some package formats or `--dry-run` to list the files a run would write.

## Support

Please report issues with these builds to [myshisheng/FlClash](https://github.com/myshisheng/FlClash/issues), not to the upstream project.

## License

FlClash is released under the [GPL-3.0 license](LICENSE).
