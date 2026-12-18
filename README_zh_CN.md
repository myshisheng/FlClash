<div align="center">

<img src="assets/images/icon.png" alt="FlClash" width="88">

# FlClash · 非官方二次修改版

**Windows x64 / Android ARM64**

[English](README.md) · **简体中文**

[下载二改版](#下载) · [本版说明](https://github.com/myshisheng/FlClash/releases/tag/mod-0.9.6-fd95195) · [从源码构建](#从源码构建)

</div>

本项目基于 [FlClash](https://github.com/concord-net/FlClash) 独立修改，**不是官方发行版**。
FlClash 是基于 Concord 内核的代理客户端，感谢原作者 [chen08209](https://github.com/chen08209) 和所有贡献者。

[官方项目](https://github.com/concord-net/FlClash) · [官方原版下载](https://github.com/concord-net/FlClash/releases) · [官网](https://concord-net.github.io/FlClash/zh)

## 功能

- **全局 SOCKS5 出口**：所有订阅共用出口列表，在仪表盘单选或关闭出口。
- **出口 IP 信息**：优先通过 IPPure 查询，显示国旗、国家或地区名称与 IP 类型。
- **Concord 内核**：规则分流、代理组、延迟测试、系统代理与 TUN 模式。
- **配置管理**：通过订阅链接或文件导入配置，内置编辑器，支持覆写脚本以及自定义规则、代理和代理组。
- **实时查看**连接、请求、DNS 查询和日志。
- **Material You 设计，融合 Apple 式交互**：支持动态取色、浅色与深色主题，连续曲率圆角，弹出面板可在几档高度间吸附，布局随屏幕从手机到桌面自适应；界面组件来自 [prism_ui](https://github.com/chen08209/prism_ui)。
- **备份与恢复**：通过 WebDAV 或本地文件。
- **平台细节**：Android 上有快捷设置磁贴、分应用代理和 Android TV 支持；桌面端有托盘菜单和全局快捷键。
- **开源无广告**，以 GPL-3.0 协议发布。

## 下载

[FlClash 0.9.6 非官方二次修改版](https://github.com/myshisheng/FlClash/releases/tag/mod-0.9.6-fd95195) 已隐藏 PRE 角标，仍为预发布版。

| 平台 | 下载 | 签名 |
| --- | --- | --- |
| Windows x64 | [安装程序（.exe）](https://github.com/myshisheng/FlClash/releases/download/mod-0.9.6-fd95195/FlClash-Unofficial-0.9.6-fd95195-windows-x64-setup.exe) | 未签名 |
| Android ARM64 | [安装包（.apk）](https://github.com/myshisheng/FlClash/releases/download/mod-0.9.6-fd95195/FlClash-Unofficial-0.9.6-fd95195-android-arm64.apk) | 调试证书，包名 `com.follow.clash.dev` |

[SHA-256 校验文件](https://github.com/myshisheng/FlClash/releases/download/mod-0.9.6-fd95195/SHA256SUMS) · [对应源码（fd95195）](https://github.com/myshisheng/FlClash/tree/fd951957163df4ae292b4371bf7e08e627d73438) · [全部二改版本](https://github.com/myshisheng/FlClash/releases)

**无人值守的桌面环境**

FlClash 要在免责声明被接受后才会启动核心。在容器等无人点击的环境里，可在应用的环境变量中设置
`FLCLASH_ACCEPT_DISCLAIMER=1`，首次启动时即视为接受。

## 使用

**全局 SOCKS5 出口。** 所有节点和订阅（包括新添加的订阅）共用同一份出口列表、选择和开关。在仪表盘点「SOCKS5 出口」，填写服务器和端口后保存。首个出口自动启用。再次点卡片，用「＋」添加更多出口，点名称单选。开关开启时，流量先经过机场节点，再从选中的 SOCKS5 出口访问网站；关闭后由机场节点出口。直连规则不受影响。旧版各订阅的出口会合并，优先沿用当前配置的选择和开关。

也可右键或长按订阅，在「扩展 → 链式代理」管理出口。自定义仪表盘若未显示卡片，可在编辑模式中添加。

**出口 IP。** 仪表盘优先通过当前路由查询 [IPPure](https://ippure.com/MyIP-Info-API)，显示国旗、国家或地区名称及住宅/机房类型。点国旗刷新，点 IP 查看详情。纯净度为 100 减去 IPPure 风险系数，未提供系数时不打分。查询失败时使用备用来源。

**通过链接导入配置。** 打开下面格式的链接，即可把订阅导入 FlClash。`clashmeta://` 和 `flclash://` 开头的链接同样可用。

```text
clash://install-config?url=<经过 URL 编码的订阅链接>
```

**Android 自动化。** Tasker、MacroDroid 等应用可以用下面的 Action 启动 Activity，从而启动、停止或切换代理：

```text
com.follow.clash.action.START
com.follow.clash.action.STOP
com.follow.clash.action.TOGGLE
```

在电脑上也可以通过 adb 触发：

```bash
adb shell am start -a com.follow.clash.action.TOGGLE
```

## 从源码构建

需要 [Flutter](https://docs.flutter.dev/get-started/install) 3.50（正式版构建使用 3.50.3）、[Go](https://go.dev/dl/) 1.27，
以及通过 rustup 安装的 [Rust](https://rustup.rs/)。桌面端需要在对应系统上构建，Android 在任意系统上都能构建。

```bash
git clone https://github.com/myshisheng/FlClash.git
cd FlClash
flutter pub get
dart tool/package.dart windows --arch amd64 --targets exe --out build/package/windows
dart tool/package.dart android --arch arm64 --out build/package/android
dart tool/package.dart merge build/package/windows build/package/android --out dist
```

以上命令在 Windows 上构建 x64 安装程序和 Android ARM64 APK，合并安装包、清单及校验文件到 `dist/`。Flutter 构建时会一并编译 Concord 内核。

| 平台 | 额外依赖 |
| --- | --- |
| Android | 带 NDK 的 Android SDK。加上 `--arch arm64` 可以只构建单个 ABI。 |
| Windows | 带 C++ 桌面开发组件的 Visual Studio，以及打包安装程序用的 [Inno Setup](https://jrsoftware.org/isinfo.php) 6。 |

其余选项可以运行 `dart tool/package.dart --help` 查看，例如用 `--targets` 只构建部分安装包格式，用 `--dry-run` 列出这次会生成的文件。

## 支持

二改版的问题和建议请提交到 [myshisheng/FlClash](https://github.com/myshisheng/FlClash/issues)，请勿提交到官方仓库。

## 许可证

FlClash 以 [GPL-3.0 协议](LICENSE)发布。
