<div align="center">
  <img src="docs/readme-assets/logo.png" width="138" alt="OU LINK Logo" />
  <h1>OU LINK</h1>
  <p><strong>防代理断连 · 超高码率真彩 · 纯免登录零配置的跨平台开源远程桌面</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Platform-macOS%20%7C%20Windows%20%7C%20Android-1d1d1f?style=flat-square" alt="Platform" />
    <img src="https://img.shields.io/badge/Network-物理网卡直绑防掉线-10b981?style=flat-square" alt="Proxy Immune" />
    <img src="https://img.shields.io/badge/Display-120Hz%20%C2%B7%20100Mbps%2B%20%C2%B7%204%3A4%3A4-e05246?style=flat-square" alt="High Bitrate" />
    <img src="https://img.shields.io/badge/Privacy-免登录%20%C2%B7%20零云端账号库-d96b38?style=flat-square" alt="Zero Login" />
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-AGPL--3.0-52525b?style=flat-square" alt="License" /></a>
  </p>

  <p>
    <a href="https://link.jbxx.de"><strong>🌐 官方网站 (link.jbxx.de)</strong></a> ·
    <a href="https://link.jbxx.de/help/"><strong>📖 在线 GIF 帮助中心</strong></a> ·
    <a href="#-界面设计预览">界面预览</a> ·
    <a href="#-核心技术特性图文--实操动图">核心黑科技</a> ·
    <a href="#-与原版能力对比">原版对比</a> ·
    <a href="#-多端安装包说明">客户端下载</a> ·
    <a href="#-私有服务端一键部署">服务端自建</a>
  </p>
</div>

---

## 📖 项目简介

**OU LINK** 是基于 [RustDesk](https://github.com/rustdesk/rustdesk) 内核深度重构二创的跨平台远程控制工具（支持 **macOS / Windows / Android** 互控）。

针对日常**跨网络技术支持、远程协助他人反复配置/开关代理软件（Clash Verge / Mihomo / Sing-box / 旁路由网关）容易断线失联**，以及**高分屏代码文字发虚、商业账号繁琐绑定**等痛点，OU LINK 从底层网络 Socket 路由、硬件视频编码器到全套桌面交互 UI 进行了彻底重塑。

---

## 🎨 界面设计预览

摒弃传统远控软件杂乱的商业广告横幅与泛蓝套壳感，采用苹果原生工作室质感的 **「上本机双凹槽通行卡 + 下一体胶囊连接框 + 右侧悬浮胶囊快捷卷帘」** 架构，单行一体化顶栏内置 **白瓷曜石 / 奶牛珊瑚 / 松林翡翠 / 暖砂陶土** 4 套主题色与日夜模式毫秒级秒切：

<p align="center">
  <img src="docs/readme-assets/ui-showcase-dual.png" width="100%" alt="OU LINK 白天与夜晚双模态界面预览" />
</p>

---

## ⚡ 核心技术特性（图文 + 实操动图）

### 1. 物理网卡内核级直绑 —— 远程反复开关代理 / TUN 零掉线

在远程帮对方配置网络或排查代理故障时，一旦被控端开启 **系统代理** 或 **TUN 虚拟网卡模式**（如 `utun`、`Mihomo`、`Meta`、`Wintun` 接管 `0.0.0.0/0` 全局路由），传统远控流量会被瞬间劫持进代理隧道甚至命中不可用节点而直接卡死失联。

<p align="center">
  <img src="docs/readme-assets/arch-proxy-immune.png" width="100%" alt="OU LINK 物理网卡直绑防代理断连架构图" />
</p>

**OU LINK 在底层通信层（`libs/hbb_common/src/phys_net.rs`）实现了四道自动隔离防线：**
- **真实物理出口探测**：Windows 通过 `GetIpForwardTable` + `GetIfEntry` 锁定真实物理以太网/Wi-Fi 默认网关并剔除虚拟隧道接口与 `198.18.0.0/15` Fake-IP 网段；macOS 自动排除 `utun*` 锁定活跃物理网卡（如 `en0`）。
- **防 Fake-IP 物理网卡真实 DNS 直解**：即便启动前已开启 Clash / Mihomo / Sing-box `Fake-IP` 模式，对寻址域名的解析也会通过直绑物理网卡的 UDP Socket 获取真实公网 IPv4，避免关闭代理后 `198.18.x.x` 伪地址失效断连。
- **内核级 Socket 硬件强绑**：对信令、P2P 打洞与中继 Socket 自动绑定 Windows `IP_UNICAST_IF` / `IPV6_UNICAST_IF` 与 macOS `IP_BOUND_IF` / `IPV6_BOUND_IF`，同时智能放行同网段局域网与 Tailscale `100.64.0.0/10` 直连。
- **WebRTC 与系统代理免疫**：自动剥离 WebRTC ICE 虚拟网卡候选地址，HTTP/WebSocket 探测强制启用 `no_proxy` 忽略环境变量与系统注册表代理。

<p align="center">
  <img src="docs/readme-assets/demo-proxy-switch.gif" width="88%" alt="远程反复开关 Clash Verge 系统代理与 TUN 不断连实操动图" />
  <br />
  <sub>▲ 实操演示（已脱敏）：在远控会话内直接帮对方反复开启系统代理与 TUN 虚拟网卡，连接延迟稳定、全程 0 掉线</sub>
</p>

---

### 2. 纯免登录零配置秒连 + 右侧悬浮「快捷设备」卷帘

- **免注册 · 零云端账号数据库**：彻底移除账号注册登录框、云端地址簿请求及商业购买引导。不收集任何用户身份或设备清单，连接历史与设备备注 **100% 存储在用户本地磁盘**。
- **即开即连 · 跨网 P2P 打洞直连**：默认接入公共寻址节点完成跨网 NAT 打洞点对点（P2P）直连与 `Ed25519` 公钥校验，对方下载打开即显 9 位识别码；同时保留「设置 › 网络」自定义服务器入口以便按需接入私有节点。
- **右侧可收放快捷卷帘**：点击右侧边缘悬浮胶囊拉手即可展开「快捷设备」抽屉，支持从**已连接过的历史机器一键 `+` 加入快捷列表**或自定义备注名，一键发起桌面远控或文件互传。

<p align="center">
  <img src="docs/readme-assets/demo-connect-drawer.gif" width="88%" alt="快捷设备卷帘秒连实操动图" />
  <br />
  <sub>▲ 实操演示（已脱敏）：拉开右侧快捷设备卷帘一键秒连目标主机</sub>
</p>

---

### 3. 100Mbps+ 超高码率、120Hz 高刷与 macOS 硬编稳帧

- **突破码率与色彩瓶颈**：默认启用 **60 FPS** 并支持 **120Hz** 高帧率同步，自定义峰值码率上限解锁至 **5000%**（支持 **50 ~ 120Mbps+** 局域网/高速直连原画传输），支持 **`YUV 4:4:4` 真彩全色度采样**，远程写代码、改 YAML 配置文件时细小彩字锐利无彩边。
- **macOS `VideoToolbox` 脉冲钳制**：针对苹果硬件编码器修补动态码率重配置逻辑，加入 `DataRateLimits` 峰值约束并关闭 B 帧重排（`AllowFrameReordering = false`），显著消除静止画面突然快速滚动时的硬编瞬时卡顿。

<p align="center">
  <img src="docs/help-center/assets/03-high-bitrate.gif" width="88%" alt="120Hz 超高码率与 YUV 4:4:4 调优演示" />
</p>

---

### 4. Android 移动端远程排错快捷栏

针对在外使用手机应急协助他人排查电脑配置的场景，移动端底部工具栏内置高频生产力快捷键：
- 一键触发 `Win+R` / `Spotlight`、`Alt+Tab` / `Cmd+Tab`、`Esc`、`任务管理器 / 强制退出`；
- **剪贴板按键流注入**：支持将手机剪贴板中的长串代理订阅地址或终端命令直接作为键盘字符流注入远端输入框，触控指针与手势触控一键切换。

---

## 📊 与原版能力对比

| 维度 | 上游原版 | OU LINK 定制版 |
| :--- | :--- | :--- |
| **被控端开启 Clash / Sing-box TUN** | 全局路由或 Fake-IP 改写后**易瞬间断线失联** | **物理网卡直绑 + 防 Fake-IP 真实 DNS 解析**，反复开关系统代理与 TUN 稳连不断线 |
| **首次上手与私有扩展** | 需区分公网与自建入口 | **默认跨网 P2P 打洞即开即连**，同时保留自定义 ID/中继服务器入口 |
| **账号与隐私架构** | 含云端账号登录、云地址簿及官方购买提示 | **彻底移除登录与商业入口**，零云端数据库，记录纯本地保存 |
| **画质与硬编表现** | 默认码率保守，macOS 切屏易突发码率抖动 | **100Mbps+ / 120Hz / YUV 4:4:4** + `VideoToolbox` 稳帧补丁 |
| **桌面交互体验** | 传统左右分栏 + 底部多页签列表 | **上下双凹槽通行卡 + 一体胶囊连接框 + 右侧快捷卷帘 + 4 套配色秒切** |

---

## 📦 多端安装包说明

可在仓库右侧 **[Releases](../../releases)** 页面获取对应平台构建产物：

| 安装包文件名 | 适用系统 | 推荐使用场景 |
| :--- | :--- | :--- |
| `OU-LINK-1.5.3-windows-x64-portable.zip` | Windows 10 / 11 (64位) | **免安装绿色版压缩包（推荐浏览器下载）**：避免 Edge/Chrome 下载栏误拦，解压后双击即显 ID |
| `OU-LINK-1.5.3-windows-x64-portable.exe` | Windows 10 / 11 (64位) | **免安装绿色单文件版**：双击直接显示 ID，用完即关不留后台服务 |
| `OU-LINK-1.5.3-windows-x64-install.exe` | Windows 10 / 11 (64位) | **系统服务标准安装版**：支持开机自启、UAC 提权窗口交互与锁屏无人值守 |
| `OU-LINK-1.5.3-macos-arm64.dmg` | macOS (Apple Silicon M 系列) | 原生 `arm64` 编译，支持 `ScreenCaptureKit` 高帧率采集与硬编稳帧 |
| `OU-LINK-1.5.3-macos-x86_64.dmg` | macOS (Intel) | Intel 芯片 Mac 主控与被控端 |
| `OU-LINK-1.5.3-android-arm64.apk` | Android 手机 / 平板 (ARM64) | 独立包名安装，内置远程排错快捷键盘栏 |

<details>
<summary><strong>🍎 附：macOS 首次作为「被控端」时的系统权限开启向导（点击展开动图）</strong></summary>
<br />
<p>若仅用本台 Mac 远程控制其他电脑无需任何额外权限；若需要他人控制本台 Mac，在「系统设置 › 隐私与安全性」中依次勾选开启 OU LINK 的<strong>录屏与系统录音、辅助功能、输入监控</strong>即可：</p>
<p align="center">
  <img src="docs/help-center/assets/04-mac-permissions.gif" width="86%" alt="macOS 被控权限开启向导" />
</p>
</details>

---

## 🛠️ 私有服务端一键部署

如果你想基于本项目自行搭建私有中继与信令节点，仓库 `deploy/` 目录已提供开箱即用的自动化脚本（默认开启 `-k _` 强制密钥校验，防止未授权客户端盗刷带宽）：

1. **Windows Server / Windows 桌面系统一键部署**
   ```powershell
   # 以管理员身份打开 PowerShell 执行
   .\deploy\install-oulink-server.ps1
   ```
2. **Linux Docker Compose 部署**
   ```bash
   cd deploy && docker compose up -d
   ```
3. **防火墙 / 安全组放行端口**
   - `TCP`: `21115`, `21116`, `21117`, `21118`, `21119`
   - `UDP`: `21116`

---

## 🔒 安全与开源协议

- **端到端加密**：控制流与音视频流全程采用 `Ed25519` 公钥验签与 `NaCl` 端到端对称加密，中继节点仅转发密文数据流，无法解密任何画面或按键内容。
- **开源许可证**：本项目基于 [rustdesk/rustdesk](https://github.com/rustdesk/rustdesk) 二次开发，遵循 **[GNU AGPL-3.0](LICENSE)** 开源许可证发布。
