# OU LINK

**OU LINK** 是基于 [RustDesk](https://github.com/rustdesk/rustdesk) `1.5.3` 深度定制的开源跨平台远程桌面客户端（支持 **macOS / Windows / Android** 三端互控），专为**高码率低延迟桌面操控**以及**远程协助他人反复配置/开关代理软件（Clash Verge / Mihomo / Sing-box / v2rayN）不断连**而设计。

---

## 核心定制特性

### 1. 代理免疫与物理网卡强绑定（防断连核心）
在远程帮其他用户调试代理软件时，一旦被控端开启 **TUN 增强模式**（创建 `Meta`、`Mihomo`、`wintun`、`utun` 等虚拟网卡接管全局路由）或切换至无法连通的节点，传统远程桌面往往瞬间掉线失联。

OU LINK 在底层通信库 `libs/hbb_common/src/phys_net.rs` 实现了三层防护：
- **自动识别真实物理出口网卡**：在 Windows 通过 `GetIpForwardTable` + `GetIfEntry` 精确匹配 `0.0.0.0/0` 物理默认网关并过滤虚拟隧道网卡与 `198.18.0.0/15` Fake-IP 网段；在 macOS 自动排除 `utun*` 接口锁定活跃物理网卡（如 `en0`）。
- **Socket 级物理网卡强绑**：对信令、P2P 打洞与中继 Socket 自动绑定 Windows `IP_UNICAST_IF` / `IPV6_UNICAST_IF` 与 macOS `IP_BOUND_IF` / `IPV6_BOUND_IF`，同时对局域网同子网及 Tailscale `100.64.0.0/10` 直连智能放行。
- **WebRTC ICE 与系统代理隔离**：WebRTC 自动屏蔽代理虚拟网卡候选地址，HTTP 客户端强制 `no_proxy` 忽略系统环境变量与注册表代理。

### 2. 高码率解锁与 macOS 硬编防卡顿
- **高码率与高帧率**：默认启用 **60 FPS**，画质滑块上限提升至 **5000%**（局域网/优质直连下支持 **30 ~ 100+ Mbps** 超高码率与 **120Hz** 高刷），内置一键场景预设（`5G 省流` / `高清` / `超清高码` / `局域网满血`），支持 `YUV 4:4:4` 真彩编码。
- **macOS `VideoToolbox` 突发码率钳制**：修补 FFmpeg `videotoolboxenc` 动态码率更新逻辑，增加 `DataRateLimits` 峰值码率上限约束与关闭 B 帧重排（`AllowFrameReordering = false`），消除静止转运动时的卡顿。

### 3. 开箱即用与移动端运维快捷栏
- **内置信令/中继免配置**：客户端已内置专属服务器地址与 `Ed25519` 公钥，默认开启局域网自动发现与本地 IP 直连。其他用户下载免安装单文件版打开即显示设备码，无需任何配置。
- **Android 远程运维快捷栏**：新增一键发送 `Win+R` / `Spotlight`、`Alt+Tab` / `Cmd+Tab`、`任务管理器 / 强制退出`，以及**「注入剪贴板」**按钮（将手机剪贴板内的代理订阅链接或长文本直接作为按键流注入远端输入框）。

---

## 安装包说明（GitHub Releases）

| 安装包文件名 | 适用系统 | 用途说明 |
| :--- | :--- | :--- |
| `OU-LINK-1.5.3-windows-x64-portable.exe` | Windows 10/11 (x64) | **免安装单文件绿色版**：发给其他用户双击即连，用完即关 |
| `OU-LINK-1.5.3-windows-x64-install.exe` | Windows 10/11 (x64) | **标准安装版**：注册系统服务，支持开机自启与锁屏控制 |
| `OU-LINK-1.5.3-macos-arm64.dmg` | macOS (Apple Silicon M 系列) | 原生启用 `ScreenCaptureKit` 与硬件编解码 |
| `OU-LINK-1.5.3-macos-x86_64.dmg` | macOS (Intel) | Intel Mac 桌面主控/被控端 |
| `OU-LINK-1.5.3-android-arm64.apk` | Android 手机/平板 (64位) | 独立包名 `com.oulink.remote`，可与原版共存 |

---

## 服务端自部署指南

仓库 `deploy/` 目录提供了一键部署脚本（强制开启 `-k _` 密钥校验防止中继带宽被盗刷）：
- **Windows Server / 桌面版一键部署**：以管理员身份运行 `deploy/install-oulink-server.ps1`
- **Linux Docker 部署**：使用 `deploy/docker-compose.yml`（`docker compose up -d`）
- **需放行防火墙/安全组端口**：TCP `21115-21119`、UDP `21116`

---

## 开源协议

本项目基于 [rustdesk/rustdesk](https://github.com/rustdesk/rustdesk) 二次开发，遵循 **[AGPL-3.0](LICENSE)** 开源许可证发布。
