<div align="center">

# WANHE AI · Claude 防封守护（WANHE-ClaudeGuard `v2.1.0`）

**跨平台 Claude Desktop + Claude Code CLI 防泄漏、多账号隔离与一键还原安全工作台**  
**Windows 10/11 原生 WebView2 桌面端 · macOS（Apple Silicon `arm64` + Intel `x86_64`）· Linux Beta**

[![Release](https://img.shields.io/badge/Release-v2.1.0-10B981?style=flat-square)](https://github.com/wanhelove-max/wanhe-claude-guard/releases/tag/v2.1.0)
[![Windows x64](https://img.shields.io/badge/Windows-10%2F11%20WebView2-2563EB?style=flat-square)](#三端一键下载与安装)
[![macOS Universal](https://img.shields.io/badge/macOS-arm64%20%2B%20x86__64-09090B?style=flat-square)](#macos-原生安装apple-silicon--intel)
[![Linux Beta](https://img.shields.io/badge/Linux-Beta%20CLI-EA580C?style=flat-square)](#linux-beta-部署指引)
[![License: AGPL-3.0-only](https://img.shields.io/badge/License-AGPL--3.0--only-09090B?style=flat-square)](LICENSE)
[![图文教程](https://img.shields.io/badge/完整图文教程-ai.wanhe.info-09090B?style=flat-square)](https://ai.wanhe.info/tools/claude-guard/)
[![AI 订阅与美服云端](https://img.shields.io/badge/Claude%20稳用%20%2F%20美服云端-sub.wanhe.info-C2410C?style=flat-square)](https://sub.wanhe.info/claude/)

</div>

---

> **v2.1.0 重磅跨平台与上游同步升级（2026-12-05）**
> 1. **补齐三端原生发行**：除 **Windows 10/11 原生 Edge WebView2 桌面安全工作台** 外，正式通过 GitHub Actions `macos-15` 自动构建并同步发行 **macOS Apple Silicon（`arm64`）与 Intel（`x86_64`）`.dmg` 安装包** 及 **Linux Beta 压缩包**；
> 2. **完整同步上游 [YOURSJEYO/claude-switcher](https://github.com/YOURSJEYO/claude-switcher) 最新 9 项安全提交（截至 PR `#61`）**：
>    - 新增 **按账号绑定固定出口 IP 硬闸（`set-bound-ip <公网IPv4|auto|clear>`）**，同时强制校验目标国家红线与 Fake-IP / 内网 / CGNAT 防呆，拦截「同国家换线漂移」导致的风控；
>    - 原生兼容 **Clash Party / Mihomo Party（`verge-mihomo*`）** 与 **以太网 IPv6 检测**；
>    - macOS 版新增 **Claude 桌面版空闲自动退出（5 / 10 / 30 分钟）** 与 ASN 多源兜底；
> 3. **WANHE 独家 Windows 防火墙硬锁死 + 4 步可回读安全还原**：继续独家保留 **Windows 防火墙出站硬锁死（同时覆盖经典版/商店 MSIX 版 Desktop + `claude.exe` CLI + Anthropic 主网段 + hosts 域级熔断）**、**2 秒周期带心跳保镖** 及 **全量 `SHA-256` 一致性核验**。
>
> 📖 **完整 5 步图文安装与排查手册**：**[https://ai.wanhe.info/tools/claude-guard/#tutorial](https://ai.wanhe.info/tools/claude-guard/#tutorial)**  
> ☁️ **不想在本地折腾任何代理、防火墙或软路由？** 也可直接了解 **[WANHE 私人云端 Claude 工作空间（含 44 美元美国独享服务器，¥999/月）](https://sub.wanhe.info/claude/)**，打开浏览器即稳跑。

---

## 目录

1. [界面实拍预览（浅色工作态 / 暗夜防火墙锁死态）](#一界面实拍预览)
2. [为什么 Anthropic / Claude 频繁封号？6 大真实风控红线](#二为什么-claude-会封号6-大真实风控红线)
3. [核心防护架构：锁死、保镖、安检与 4 步安全还原](#三核心防护架构锁死保镖安检与-4-步安全还原)
4. [三端一键下载与安装（Windows / macOS / Linux）](#三端一键下载与安装)
5. [18 项启动前硬性安检与新增「账号绑定出口 IP 硬闸」详解](#五18-项启动前安检与账号绑定出口-ip-硬闸详解)
6. [Windows 常用高级命令（绑定出口 IP / 加密快照 / 诊断导出）](#六windows-常用高级命令与自动化参数)
7. [macOS 空闲自动退出与三层守护说明](#七macos-空闲自动退出与三层守护说明)
8. [Linux Beta 部署指引](#linux-beta-部署指引)
9. [代理客户端兼容矩阵（Clash Verge / Clash Party / FlClash / sing-box / v2rayN）](#九代理客户端兼容矩阵)
10. [完整校验码（SHA-256）与安全审计边界](#十sha-256-完整校验与安全审计边界)
11. [常见问题排错 FAQ（15 题全覆盖）](#十一常见问题排错-faq15-题全覆盖)
12. [软硬结合：WANHE AI 防封生态与商业托管方案](#十二软硬结合wanhe-ai-防封生态)
13. [开源许可（GNU AGPL-3.0-only）与上游修改声明](#十三开源许可与第三方声明gnu-agpl-30-only)

---

## 一、界面实拍预览

### 1. 浅色工作态（默认，与 WANHE AI 官网同源设计语言）
![WANHE Claude 防封守护浅色工作态](assets/ui-light-v2.png)

### 2. 暗夜模式 · 防火墙硬锁死态（Desktop + Claude Code CLI 双目标阻断）
![WANHE Claude 防封守护暗夜防火墙硬锁死态](assets/ui-dark-locked-v2.png)

---

## 二、为什么 Claude 会封号？6 大真实风控红线

绝大多数开发者明明买了「独享账号」甚至「美国信用卡正价订阅」，仍然在一周内触发封号或二次 Portal KYC，核心原因几乎全部落在以下 6 个**本地网络与环境泄漏点**：

| 序号 | 真实触发场景 | 为什么致命？ | WANHE-ClaudeGuard 如何阻断 |
| :---: | :--- | :--- | :--- |
| **01** | **代理断线 / 电脑休眠唤醒瞬间直连** | 代理客户端重启、TUN 网卡闪断那 1–2 秒，后台挂着的 Claude Desktop 或 `claude.exe` 会瞬间用国内真实 IP 发出心跳包，直接被标记为高危地区登录 | **Windows 防火墙出站硬锁死** + **2 秒周期带心跳全家族进程急停保镖**，代理或 TUN 任一掉线立即秒杀进程 |
| **02** | **共享机场 / 节点自动切换漂移** | 机场开启「自动测速/故障转移」后，同一账号在 1 小时内先后从新加坡、美国、日本甚至香港出网，风控模型直接判异常 | **v2.1.0 新增「按账号绑定出口 IP 硬闸（`$BOUND_IP`）」**，不仅校验国家红线，出口 IP 漂移到同国家另一条线也立刻红灯拦截 |
| **03** | **IPv6 旁路泄漏（Wi-Fi & 以太网）** | 很多代理工具只接管 IPv4 流量，本机运营商分配的 IPv6 直接裸奔连到 Anthropic 边缘节点，暴露真实归属地 | 启动前强制检测全网卡（含以太网）IPv6 绑定状态，一键修复关闭，还原日常系统时按原始基线逐卡恢复 |
| **04** | **系统时区 / 区域格式与出口国矛盾** | 出口 IP 在美东，操作系统时区仍是 `China Standard Time (UTC+8)` 且区域格式为 `zh-CN`，客户端遥测一眼穿帮 | 一键对齐目标国家时区与区域格式；平时不写代码点「断连并还原日常系统」4 步无损恢复中文环境 |
| **05** | **多账号共用同一本地缓存卷** | 在同一个 Claude 桌面端反复登出/登录多个账号，底层 IndexedDB、Cookie 与设备指纹残留交叉关联，导致「一封全封」 | **A / B / C / D 独立物理数据槽位** + **`.csnap` 加密快照**，换号前强制实时复检且严格隔离目录 |
| **06** | **DNS / WebRTC 泄漏与分流规则被覆写** | 机场订阅更新后把 Anthropic 域名误配到 `DIRECT` 直连，或浏览器 WebRTC 暴露局域网/真实公网 IP | 启动前自动核验代理规则置顶、DNS 防漏与可选 IP 信誉四联检，未过全检拒绝放行 |

---

## 三、核心防护架构：锁死、保镖、安检与 4 步安全还原

```mermaid
flowchart TD
    A["打开 WANHE-ClaudeGuard"] --> B{"当前系统状态"}
    B -->|"默认安全态（日常上网/未启动 Claude）"| C["LOCKED 防火墙出站硬锁死<br/>阻断 Desktop + MSIX + claude.exe + Anthropic 网段/hosts"]
    C --> D["点击「安检并解锁进入工作态」"]
    D --> E["锁死态安全核验通道<br/>保持全部 Claude 进程=0 与程序防火墙阻断"]
    E --> F{"18 项安检 + 绑定出口 IP 硬闸"}
    F -->|"任意红灯 / 出口漂移 / 国家不符"| G["拦截放行 · 保持全锁死<br/>提示具体失败项或一键修复"]
    F -->|"全部通过（全绿）"| H["原子解除锁死 · 挂载 2 秒心跳保镖<br/>安全启动 Claude Desktop / Claude Code CLI"]
    H --> I{"保镖每 2 秒巡检<br/>代理内核 × 有效路由 TUN"}
    I -->|"代理断线 / TUN 掉线 / 手动锁死"| J["立即终止 Desktop + claude.exe + claude-code<br/>防真实 IP 泄漏"]
    H --> K["工作结束：点击「断连并还原日常系统」"]
    K --> L["Step 1 启用并核验防火墙锁死 → Step 2 清零残留进程<br/>→ Step 3 按 system-baseline.json 还原时区/地区/IPv6/DNS<br/>→ Step 4 保持锁死防误触"]
```

### 四大独家工程细节（全部源码可审计）

1. **Windows 防火墙 + hosts 双目标组合硬锁死（Desktop + CLI）**：
   - 启用锁死后，写入专用防火墙规则组 `WANHE-ClaudeGuard-Lockdown`，自动识别经典版安装路径、Microsoft Store MSIX 版 `Claude.exe`、以及本地 `claude.exe`（Claude Code CLI）建立出站阻断，并加挂 Anthropic 主 IP 段与 `hosts` 域级熔断块；
   - **锁死态安全核验通道**：点击解锁时不会先「裸奔放行再体检」，而是保持程序级防火墙阻断与进程清零，仅临时放行体检所需探针，全部启用的安检项通过后才原子解锁；任一失败立即恢复全锁死。
2. **2 秒周期带心跳全家族急停守卫**：
   - 后台计划任务自动解除 Windows 默认的 72 小时运行超时限制与「使用电池时停止」限制，并配置异常自动重启，每次巡检写入实时心跳时间戳；
   - 一旦检测到锁死态或「代理内核 × 有效路由 TUN」任一离线，精准终止 Claude 桌面版、`claude.exe` 及 `@anthropic-ai/claude-code` 进程（**不误杀**仅调用 `@anthropic-ai/sdk` 的其他 Node.js 业务进程）。
3. **4 步可回读校验「断连并还原日常系统」**：
   - 首次修改系统前自动落盘完整基线 `system-baseline.json`（v2 结构，记录原始时区、用户区域格式、以及每张物理/虚拟网卡原本的 IPv6 启用状态）；
   - 点击一键还原时严格按序执行并**逐项回读验证**：① 启用并核验防火墙硬锁死 → ② 清零 Desktop/CLI 确认 0 残留 → ③ 按基线精准还原时区、区域格式与各网卡原始 IPv6 并刷新 DNS 缓存 → ④ 保持防火墙锁死状态防误点图标。
4. **A / B / C / D 物理槽位隔离与 `.csnap` 加密快照**：
   - 切换账号前由核心脚本强制执行实时复检并确认未锁死，随后原子交换 Claude 桌面版独立数据卷；
   - 支持导出/导入带密码的 `.csnap` 加密快照，方便跨设备安全迁移备份（注：Claude Code CLI 凭据独立位于 `~/.claude`，受防火墙锁死与 2 秒保镖保护，A–D 槽位仅管理桌面端数据卷）。

---

## 三端一键下载与安装

> 请务必从本仓库 [GitHub Releases](https://github.com/wanhelove-max/wanhe-claude-guard/releases/latest) 下载官方发行包，并对照下方 `SHA-256` 校验码核验文件完整性。

### 1. Windows 10 / 11（推荐 · 原生 Edge WebView2 桌面工作台）

- 📦 **一键解压即用包（含 WebView2 桌面端 + 配套 DLL + 完整源码 + LICENSE + THIRD-PARTY-NOTICES）**：  
  👉 **[WANHE-ClaudeGuard-2.1.0-Windows.zip (556.0 KB)](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.1.0/WANHE-ClaudeGuard-2.1.0-Windows.zip)**
- ⚙️ **系统运行前提**：
  - **Windows 11**：系统已原生内置 Microsoft Edge WebView2 Runtime，解压即双击运行；
  - **Windows 10（早期版本）**：若启动提示缺少 WebView2 Runtime，请先安装微软官方独立常青版运行库：  
    👉 **[Microsoft Edge WebView2 Evergreen Runtime 官方下载（微软官网）](https://developer.microsoft.com/zh-cn/microsoft-edge/webview2/#download-section)**
- 🚀 **3 步快速上手**：
  1. 将 `WANHE-ClaudeGuard-2.1.0-Windows.zip` **完整解压到同一个英文路径目录**（例如 `D:\Tools\WANHE-ClaudeGuard\`），切勿把 `.exe` 单独拖到桌面运行；
  2. 右键以管理员身份运行 `WANHE-ClaudeGuard.exe`（防火墙锁死、IPv6 修复、计划任务保镖需要管理员权限）；
  3. 先开启你的代理客户端（开启 TUN 模式并选中独享纯净节点），点击界面 **「运行安检并解锁」**，全绿后即可放心使用 Claude Desktop / Claude Code CLI；不用时点 **「断连并还原日常系统」** 即可安心切回国内日常环境。

---

### macOS 原生安装（Apple Silicon & Intel）

`v2.1.0` 起已通过 GitHub Actions `macos-15` 同步构建原生 macOS 双架构发行包（基于上游 `YOURSJEYO/claude-switcher` 最新版，含空闲自动退出与三层守护）：

| 芯片架构 | 适用机型 | 下载包 |
| :--- | :--- | :--- |
| **Apple Silicon (`arm64`)** | M1 / M2 / M3 / M4 系列 Mac | [WANHE-ClaudeGuard-2.1.0-macOS-arm64.dmg](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.1.0/WANHE-ClaudeGuard-2.1.0-macOS-arm64.dmg) / [.zip](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.1.0/WANHE-ClaudeGuard-2.1.0-macOS-arm64.zip) |
| **Intel (`x86_64`)** | Intel 芯片旧款 Mac | [WANHE-ClaudeGuard-2.1.0-macOS-x86_64.dmg](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.1.0/WANHE-ClaudeGuard-2.1.0-macOS-x86_64.dmg) / [.zip](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.1.0/WANHE-ClaudeGuard-2.1.0-macOS-x86_64.zip) |
| **完整安装工具包** | 需附带 CLI 脚本与守护配置 | [WANHE-ClaudeGuard-2.1.0-macOS-installer-kit.zip](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.1.0/WANHE-ClaudeGuard-2.1.0-macOS-installer-kit.zip) |

> **macOS 首次打开提示「无法验证开发者 / 已损坏」怎么办？**  
> 开源未付费签名应用在 macOS Gatekeeper 下属于正常提示，把 App 拖进 `/Applications` 后在终端执行一次隔离属性清除即可：
> ```bash
> xattr -dr com.apple.quarantine "/Applications/Claude切换器.app"
> ```

---

### Linux Beta 部署指引

适合在 Ubuntu / Debian / Arch 桌面端或开发机运行 Claude Code CLI 与防泄漏守护：

- 📦 **下载包**：[WANHE-ClaudeGuard-2.1.0-Linux.tar.gz](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.1.0/WANHE-ClaudeGuard-2.1.0-Linux.tar.gz)
- 🛠️ **安装步骤**：
  ```bash
  tar -xzf WANHE-ClaudeGuard-2.1.0-Linux.tar.gz
  cd WANHE-ClaudeGuard-2.1.0-Linux/linux
  chmod +x *.sh
  ./install.sh
  ```

---

## 五、18 项安检与「账号绑定出口 IP 硬闸」详解

每次启动前与切换账号前，核心引擎会对本地环境做完整体检；**硬性闸门（Hard Gate）任一不通过即阻断放行**：

| 类别 | 检查项 | 级别 | 作用说明 |
| :--- | :--- | :---: | :--- |
| **代理链路** | 代理内核存活 | **硬闸** | 校验 `verge-mihomo*`（含 Clash Party）/ `FlClashCore` / `sing-box` / `WireGuard` 真实内核进程 |
| **代理链路** | TUN 虚拟网卡在线 | **硬闸** | 优先核验 `198.18.*` Fake-IP 段或有效 UP 路由虚拟网卡，防仅开 HTTP 系统代理漏掉 CLI 流量 |
| **出口校验** | 目标国家一致性 | **硬闸** | 核验真实出口国家等于 `$COUNTRY_TARGET`（如 `US` / `SG` / `JP`），严防误入受限地区 |
| **出口校验** | **账号绑定出口 IP（v2.1.0 新增）** | **硬闸** | 开启 `set-bound-ip` 后，出口 IP 必须**同时满足目标国家且精确等于绑定公网 IPv4**，杜绝同国家换线漂移 |
| **防漏规则** | 规则置顶校验 | 常规 | 检查 Anthropic 核心域名是否命中代理组而非 `DIRECT` |
| **网络防漏** | IPv6 关闭状态（含以太网） | **硬闸** | 检测所有物理/以太网适配器 `ms_tcpip6` 绑定，杜绝 IPv6 绕过代理直连 |
| **网络防漏** | DNS 泄漏自检 | 常规 | 核验解析出口不落入国内运营商 DNS |
| **环境伪装** | 系统时区对齐 | 常规 | 检查 Windows 时区是否与出口国家一致 |
| **环境伪装** | 区域格式对齐 | 常规 | 检查当前用户 Locale（如 `en-US`）是否匹配 |
| **守护进程** | 2 秒心跳保镖状态 | **硬闸** | 核验计划任务运行中、心跳鲜活且已解除 72 小时/电池停机限制 |
| **锁死校验** | 防火墙硬锁状态 | 实时 | 回报 `WANHE-ClaudeGuard-Lockdown` 规则组对经典版/MSIX/CLI 与 hosts 熔断覆盖情况 |
| **进阶可选** | IP 48h 历史漂移 & 四联信誉检 | 可选 | 支持接入 IP 信誉源（AbuseIPDB / Scamalytics 等）自定义风险阈值与缓存天数 |

---

## 六、Windows 常用高级命令与自动化参数

除图形界面外，高阶开发者可直接调用 `Source\windows\claude-switch.ps1` 进行脚本编排与定时巡检：

```powershell
# 1. 查看 18 项详细安检结果（文本 / JSON）
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" checkdetail
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" check-json

# 2. 【v2.1.0 新增】为当前账号绑定固定出口公网 IP（升级为恒定硬闸）
#    auto  = 自动探测当前出口并锁定（自动拦截非目标国家、内网、198.18 Fake-IP）
#    IPv4  = 手动绑定指定独享静态家宽 IP
#    clear = 清除绑定，退回按目标国家判定
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" set-bound-ip auto
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" set-bound-ip 203.0.113.45
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" get-bound-ip
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" set-bound-ip clear

# 3. 切换代理客户端识别模式（含 Clash Party / FlClash / sing-box / v2rayN）
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" set-client clash-verge
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" set-client auto

# 4. 一键自动修复（时区 / IPv6 / DNS / 加固保镖任务）
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" fix

# 5. A / B / C / D 账号槽位安全切换与导出加密快照
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" switch A
powershell -NoProfile -File "$env:USERPROFILE\.claude-switcher\claude-switch.ps1" export-diagnostics
```

---

## 七、macOS 空闲自动退出与三层守护说明

同步上游 `YOURSJEYO/claude-switcher` 最新版 macOS 能力（详见仓库内 [docs/](docs/) 与 [app/](app/)）：
- **空闲自动退出（PR `#60`）**：可在菜单栏设置 **5 / 10 / 30 分钟空闲自动退出 Claude 桌面版**，人离开工位忘关软件时自动收尾，防止长时间挂机遭遇代理波动；
- **三层防线**：`LaunchAgent` 后台保镖 + 状态栏实时绿/黄/红灯 + 切换账号前 18 项环境复检；
- **ASN 多源兜底 & 显式「退出并关闭 Claude」**：多接口交叉判定机房/住宅 ASN，避免单探测源超时误报。

---

## 九、代理客户端兼容矩阵

| 客户端 | 支持状态 | 模式值 (`set-client`) | 关键注意事项 |
| :--- | :---: | :--- | :--- |
| **Clash Verge Rev** | ✅ 完整支持 | `clash-verge` | 务必开启 **TUN 模式**（内核 `verge-mihomo*`） |
| **Clash Party / Mihomo Party** | ✅ **v2.1.0 原生支持** | `clash-verge` / `auto` | `v2.1.0` 升级通配符识别 `verge-mihomo*`，不再误报内核离线 |
| **FlClash** | ✅ 完整支持 | `flclash` | 校验真实内核进程 `FlClashCore`，并支持配置外部控制器端口 |
| **sing-box / v2rayN (Real-IP TUN)** | ✅ 完整支持 | `sing-box` / `auto` | 需开启 TUN 虚拟网卡，支持非 `198.18` 真实 IP TUN 路由校验 |
| **WireGuard / 软路由网关** | ✅ 支持 | `wireguard` / `other` | 若使用硬件预调软路由一机一 WiFi 直连，模式选 `other` |

---

## 十、SHA-256 完整校验与安全审计边界

### Windows `v2.1.0` 官方 SHA-256 校验码（与 [SHA256SUMS.txt](SHA256SUMS.txt) 100% 一致）

```text
8d9937cfdf3daf31ea29eac471a4d3a5ed825e71b6d9d6f5915e196958cb7e74  WANHE-ClaudeGuard-2.1.0-Windows.zip
a9f0db1fdfe3152255d06c346b94bd279567220220e742afb568fb3ced1907b6  WANHE-ClaudeGuard-2.1.0-Windows/WANHE-ClaudeGuard.exe
```

> macOS（`arm64` / `x86_64`）与 Linux `v2.1.0` 发行包的实时校验码由 GitHub Actions 自动生成并随 release 附带在 `SHA256SUMS-macos-linux.txt` 中。

### 本地一键核验命令（Windows PowerShell / CMD）

```cmd
certutil -hashfile WANHE-ClaudeGuard-2.1.0-Windows.zip SHA256
```

### 安全与隐私边界声明（详见 [Source/SECURITY.md](Source/SECURITY.md)）
- **0 遥测 / 0 凭据上传**：本工具不收集、不上传任何账号密码、Cookie、Session Token 或对话记录；
- **纯本地源码透明**：所有 PowerShell 逻辑、C# 启动器（`Source/Launcher.cs`）、前端界面（`Source/ui/index.html`）与 macOS/Linux 脚本 100% 开源可逐行审查，且支持使用 `Source\Build.ps1` 在本地从源码自行重编译 `WANHE-ClaudeGuard.exe`。

---

## 十一、常见问题排错 FAQ（15 题全覆盖）

<details>
<summary><b>Q1. 解压后双击 WANHE-ClaudeGuard.exe 提示缺少 WebView2 或白屏？</b></summary>

1. 请确认已把 ZIP **完整解压**到同一文件夹（`Microsoft.Web.WebView2.Core.dll`、`Microsoft.Web.WebView2.WinForms.dll`、`WebView2Loader.dll` 必须与 `.exe` 同目录）；
2. Windows 10 旧版本请先安装微软官方 [Edge WebView2 Evergreen Runtime](https://developer.microsoft.com/zh-cn/microsoft-edge/webview2/#download-section) 后重新打开。
</details>

<details>
<summary><b>Q2. 为什么刚打开软件显示「锁死中 / LOCKED」，打不开 Claude？</b></summary>

这是**有意设计的防泄漏默认状态（Fail-Closed）**。在未通过代理与环境体检前，防火墙硬锁会阻止误点图标导致真实国内 IP 泄漏。只需先开启你的纯净代理与 TUN，再点界面上的「安检并解锁」即可放行。
</details>

<details>
<summary><b>Q3. 用完 Claude 想恢复国内正常上网、时区和 IPv6 怎么办？</b></summary>

直接点击界面的 **「断连并还原日常系统」** 按钮：程序会先锁死 Claude 出口并清零进程，再严格按首次运行备份的 `system-baseline.json` 恢复你的原始中国时区、中文区域格式和每张网卡原来的 IPv6 状态，并刷新 DNS 缓存。
</details>

<details>
<summary><b>Q4. 我用的是 Clash Party（原 Mihomo Party），之前识别不到内核怎么办？</b></summary>

升级到 **`v2.1.0`** 即可！我们已同步上游 PR `#54/#56/#57`，使用 `verge-mihomo*` 通配匹配内核进程，直接选 `clash-verge` 或 `auto` 模式即可正常识别。
</details>

<details>
<summary><b>Q5. 我用有线网口（以太网）而不是 Wi-Fi，IPv6 体检能覆盖吗？</b></summary>

可以。`v2.1.0` 已覆盖全部活跃网卡（含以太网、Wi-Fi 与虚拟适配器）的 IPv6 检测与基线还原。
</details>

<details>
<summary><b>Q6. 什么是「账号绑定出口 IP 硬闸」？我需要开吗？</b></summary>

如果你使用的是**独享静态住宅 IP**（强烈推荐），运行 `set-bound-ip auto` 可以把当前公网 IP 钉死到配置里。以后哪怕节点意外漂移到同国家的另一个机房 IP，体检也会直接红灯拦截，防止账号被判多 IP 异常。若你用动态家宽，保持默认空值（仅按国家校验）即可。
</details>

<details>
<summary><b>Q7. 为什么 `set-bound-ip` 拒绝绑定 `198.18.x.x` 或 `10.x.x.x`？</b></summary>

`198.18.0.0/15` 是代理 TUN 的 Fake-IP 段，`10.x` / `192.168.x` / `100.64.x` 是内网与 CGNAT 段，都不是真实公网出口。`v2.1.0` 加入了严格的公网单播防呆，防止把假地址固化导致误判。
</details>

<details>
<summary><b>Q8. Microsoft Store 下载的 MSIX 商店版 Claude Desktop 能锁死吗？</b></summary>

可以！`wanhe-lockdown.ps1` 会同时枚举经典安装目录与 WindowsApps MSIX 商店版安装路径，并在界面明确展示每个目标的防火墙覆盖状态。
</details>

<details>
<summary><b>Q9. Claude Code CLI（终端版 `claude` 命令）也受保护吗？</b></summary>

受保护。防火墙锁死会同步覆盖 `claude.exe` 出站流量及 Anthropic 域级/网段熔断，2 秒保镖也会在断网时同步终止 `claude.exe` 与 `@anthropic-ai/claude-code` 进程（不误杀其他普通 Node.js 服务）。
</details>

<details>
<summary><b>Q10. A / B / C / D 四个账号槽位会切换 Claude Code CLI 的登录态吗？</b></summary>

不会。A–D 槽位管理的是 Claude Desktop 桌面端独立数据卷；Claude Code CLI 凭据独立存放在 `~/.claude`。如需多账号云端隔离轮换，可了解下方的 WANHE 私人云端工作空间方案。
</details>

<details>
<summary><b>Q11. 2 秒保镖会不会占很高 CPU 或耗电？</b></summary>

实测平均 CPU 占用低于 0.3%，仅做轻量本地进程与网卡状态查询，不发起频繁公网请求。
</details>

<details>
<summary><b>Q12. 如果软件异常关闭，防火墙锁死没解开导致打不开 claude.ai 怎么手动恢复？</b></summary>

只需重新以管理员身份打开 `WANHE-ClaudeGuard.exe` 点一次解锁，或在管理员 PowerShell 中运行：
```powershell
Remove-NetFirewallRule -Group 'WANHE-ClaudeGuard-Lockdown' -ErrorAction SilentlyContinue
```
并清理 `C:\Windows\System32\drivers\etc\hosts` 中 `# BEGIN WANHE-CLAUDE-GUARD` 与 `# END WANHE-CLAUDE-GUARD` 之间的熔断块即可。
</details>

<details>
<summary><b>Q13. 杀毒软件 / Windows Defender 报未知发布者怎么办？</b></summary>

本项目未购买昂贵商业代码签名证书，属于纯开源社区免费发行。建议先用 `certutil -hashfile` 核对上方官方 SHA-256，或直接检查 `Source/` 全部明文源码后使用 `Source\Build.ps1` 在自己电脑上一键编译出 `.exe`。
</details>

<details>
<summary><b>Q14. 用了本工具就能 100% 保证共享机场不封号吗？</b></summary>

**不能！** 防封守护解决的是「本地不泄漏、断网不裸奔、时区/IPv6/出口漂移不穿帮」；如果你底层的代理出口本身是几百人共用的高危脏机房 IP，Anthropic 依然会从 IP 声誉端封号。请务必搭配**独享纯净住宅网络**或直接使用**美国独享服务器云端空间**。
</details>

<details>
<summary><b>Q15. 我完全不想折腾本地代理、软路由和环境体检，有没有开箱即用的方案？</b></summary>

有！直接看下方「WANHE 私人云端 Claude 工作空间（¥999/月，含 44 美元美国独享服务器）」或「¥699 含纯净网封号退款档」，全托管免折腾。
</details>

---

## 十二、软硬结合：WANHE AI 防封生态

软件防泄漏守护（免费开源）+ 纯净独立网络 / 美服云端托管（商业兜底），彻底告别封号焦虑：

| 服务 / 工具 | 价格与承诺 | 适用人群与直达入口 |
| :--- | :--- | :--- |
| **Claude 独享订阅** | **¥399 / 月**（质保 30 天订阅） | 自有纯净网络、需要一人一号独立成品 → [sub.wanhe.info/claude/](https://sub.wanhe.info/claude/) |
| **Claude + WANHE 纯净网络打包** | **¥699 / 月**（**质保封号，封号退款**） | 不想找节点又怕封号血亏的个人主力 → [sub.wanhe.info/claude/](https://sub.wanhe.info/claude/) |
| **WANHE 私人云端 Claude 空间（旗舰主推）** | **¥999 / 月**（**含 44 美元美国独享服务器** + 定制闭源 UI） | 零本地代理折腾，浏览器直连稳跑 Claude Code 与实时额度看板 → [sub.wanhe.info/claude/](https://sub.wanhe.info/claude/) |
| **1 对 1 Claude 防封网络环境全套配置** | **¥2,000 / 次**（**含纯净网络** · 工程师远程验收） | 重度开发 / 工作室一次配好长期防封底座 → [sub.wanhe.info/claude/](https://sub.wanhe.info/claude/) |
| **KYC 身份与风控认证协助** | **东南亚 ¥180** · **美国 ¥350**（未过 100% 全额退） | 自有老号触发 Persona / Portal KYC 极速过审 → [sub.wanhe.info/kyc/](https://sub.wanhe.info/kyc/) |
| **免费网络体检与 IP 实验室** | **永久免费**（测速 / WebRTC / DNS / 指纹） | 启动前先测当前节点是否干净 → [net.wanhe.info](https://net.wanhe.info/) |

<p align="left">
  <img src="assets/wechat-qr.png" alt="WANHE AI 微信专属客服二维码" width="168" />
</p>

> 微信扫码添加专属顾问，备注 **`ClaudeGuard`** 可免费领取《2026 Claude 防封核查清单 + 美服云端工作空间实操图解》。

---

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=wanhelove-max/wanhe-claude-guard&type=Date)](https://star-history.com/#wanhelove-max/wanhe-claude-guard&Date)

---

## 十三、开源许可与第三方声明（GNU AGPL-3.0-only）

- **上游致谢与修改声明（2026-12-01 ~ 2026-12-05）**：
  - 本项目基于开源项目 **[YOURSJEYO/claude-switcher](https://github.com/YOURSJEYO/claude-switcher)**（GNU AGPL-3.0-only，已同步至 2026-12-04 PR `#61`）；
  - 由 **WANHE AI** 修改扩展了 Windows 原生 Edge WebView2 桌面工作台（`Source/Launcher.cs`、`Source/ui/index.html`、`Source/Build.ps1`）、`Source/windows/wanhe-lockdown.ps1` 防火墙出站硬锁死与 4 步可回读安全还原引擎、升级 2 秒带心跳急停守卫、补齐 Windows/macOS/Linux 三端 CI 发布流水线及完整中文排错文档。
- 本项目自身全部源码与可执行文件严格遵循 **GNU AGPL-3.0-only** 开源协议发布（协议全文见 [LICENSE](LICENSE)）。
- Windows 发行包中随附的 3 个 `Microsoft.Web.WebView2 1.0.2903.40` 运行时 DLL 属于微软第三方组件，其完整版权与 BSD-3-Clause 许可声明见 [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt)。
