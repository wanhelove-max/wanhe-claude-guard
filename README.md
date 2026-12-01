# WANHE AI · Claude 防封守护 v2.0（现代 WebView2 桌面安全工作台）

[![Release](https://img.shields.io/badge/Release-v2.0.0-10B981?style=flat-square)](https://github.com/wanhelove-max/wanhe-claude-guard/releases/tag/v2.0.0)
[![License: AGPL-3.0-only](https://img.shields.io/badge/License-AGPL--3.0--only-09090B?style=flat-square)](LICENSE)
[![Platform: Windows x64](https://img.shields.io/badge/Platform-Windows%2010%2F11%20WebView2-2563EB?style=flat-square)](#一键下载与校验)
[![官网教程页](https://img.shields.io/badge/图文教程与下载-ai.wanhe.info-09090B?style=flat-square)](https://ai.wanhe.info/tools/claude-guard/)

> **v2.0 架构与安全硬化升级（2026-12-01）**：升级为与 `https://ai.wanhe.info/` 同源的 **原生 Edge WebView2 桌面工作台（支持浅色/暗夜一键切换）**；新增 **Windows 防火墙出站锁死（覆盖经典/MSIX 桌面版、本地 `claude.exe` 及 Anthropic 主网段 + hosts 域级熔断）**、**2 秒周期带心跳全家族进程急停守卫** 与 **4 步可回读校验「先锁死断连 → 再安全还原日常系统」**。  
> 📖 **完整 5 步图文上手教程**：**[https://ai.wanhe.info/tools/claude-guard/#tutorial](https://ai.wanhe.info/tools/claude-guard/#tutorial)**

### 浅色工作态（默认，与 WANHE AI 独立站同源）
![WANHE Claude 防封守护 v2.0 浅色工作态](assets/ui-light-v2.png)

### 暗夜模式 · 防火墙硬锁死态（Desktop + Claude Code CLI 双目标阻断）
![WANHE Claude 防封守护 v2.0 暗夜锁死态](assets/ui-dark-locked-v2.png)

---

## 一、v2.0 核心防泄漏能力与真实边界

1. **Windows 防火墙 + hosts 组合硬锁死（Desktop + CLI 协同防护）**：
   - 启用锁死后，写入专用防火墙规则组 `WANHE-ClaudeGuard-Lockdown`（为已发现的经典版/Store MSIX 版 `Claude.exe` 与本地 `claude.exe` 建立出站阻断规则，并加挂 Anthropic 主 IP 段与 `hosts` 域级熔断块），同时在界面如实回报各目标的覆盖状态与防火墙开关状态；
   - 解锁采用**锁死态安全核验通道**：保持所有 Claude/CLI 进程清零与程序级防火墙阻断不松手，仅临时放行安检所需域校验，全部已启用安检项通过后才原子解除锁死（未通过立即恢复全锁死）。
2. **2 秒周期带心跳全家族急停守卫**：
   - 后台计划任务取消 Windows 默认 72 小时任务超时限制并启用异常自动重启，每次巡检写入实时心跳；
   - 在 `LOCKED/PARTIAL` 锁死态或「代理内核 × 有效路由 TUN」任一离线时，精准终止 Claude 桌面版、`claude.exe` 与 `@anthropic-ai/claude-code` 进程（不误杀使用 `@anthropic-ai/sdk` 的其他 Node 应用）。
3. **4 步可回读校验「断连并还原日常系统」**：
   - 首次修改系统前自动备份完整基线（`system-baseline.json` v2：原始时区、地区格式与所有网卡原有 IPv6 启用/禁用状态）；
   - 一键还原严格执行：**① 启用并核验防火墙硬锁死 → ② 清零 Desktop/CLI 进程确认 0 残留 → ③ 按基线还原时区、当前用户地区格式与各网卡原始 IPv6 并刷新 DNS 缓存，逐项回读验证 → ④ 保持防火墙锁死防误触**。
4. **多账号物理隔离与 `.csnap` 加密快照**：
   - A / B / C / D 独立槽位在切换前由核心脚本强制实时复检并验证未锁死，随后原子交换 Claude 桌面版独立数据卷（注：Claude Code CLI 凭据独立位于 `~/.claude`，受锁死与 2 秒保镖保护，A–D 槽位仅切换桌面版数据卷）。

---

## 二、一键下载与校验

- 📦 **Windows x64 一键解压即用包（含 WebView2 桌面端 + 配套 DLL + 完整源码 + LICENSE + THIRD-PARTY-NOTICES）**：  
  👉 **[WANHE-ClaudeGuard-2.0.0-Windows.zip (799.1 KB)](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.0.0/WANHE-ClaudeGuard-2.0.0-Windows.zip)**
- ⚙️ **运行前提**：Windows 11 内置 Edge WebView2 Runtime；较早版本 Windows 10 需先安装微软官方 Edge WebView2 Evergreen Runtime。请完整解压整个 ZIP 到同一目录，不要单独拖出 EXE。
- 📖 **5 步图文安装、锁死与还原教程**：[https://ai.wanhe.info/tools/claude-guard/#tutorial](https://ai.wanhe.info/tools/claude-guard/#tutorial)
- 🍎 **macOS / Linux 原生版**：前往上游原项目 [YOURSJEYO/claude-switcher Releases](https://github.com/YOURSJEYO/claude-switcher/releases/latest)

### SHA-256 完整校验码
```text
872fab03dc6c17d14e093c44d7c757c42de452aec77cd6dc24f4858f2e1f4fd0  WANHE-ClaudeGuard-2.0.0-Windows.zip
37eda02bba7365b8876fc3a955b4dfdb778619dd7b3e230ba3a34f95606a8368  WANHE-ClaudeGuard.exe
```

---

## 三、软硬结合防封生态
- ⚡ **[免费在线测速 / FingerprintJS / WebRTC 体检](https://ai.wanhe.info/tools/network-check/)**
- 📡 **[独享静态家宽 (¥299/月) & 预调软路由](https://ai.wanhe.info/network-env/)**
- 🛡️ **[Claude Pro / Max 高存活独享稳号 & KYC 协助](https://ai.wanhe.info/p/claude-pro-max/)**

<p align="left">
  <img src="assets/wechat-qr.png" alt="WANHE AI 微信专属客服二维码" width="168" />
</p>

---

## 四、开源许可与第三方声明（GNU AGPL-3.0-only）
- **修改声明（2026-12-01）**：本项目基于开源项目 **[YOURSJEYO/claude-switcher](https://github.com/YOURSJEYO/claude-switcher) v1.10.0**（GNU AGPL-3.0-only），由 **WANHE AI** 于 **2026-12-01** 修改重构为原生 Edge WebView2 桌面工作台，并新增 `wanhe-lockdown.ps1` 防火墙锁死与 4 步可校验安全还原引擎、升级 `claude-bodyguard.ps1` 2 秒带心跳守卫及桌面 `.csnap` 快照向导。
- 本项目自身源码与可执行文件完整遵循 **GNU AGPL-3.0-only** 开源协议发布（协议全文见 [LICENSE](LICENSE)）。
- 发行包中随附的 3 个 `Microsoft.Web.WebView2 1.0.2903.40` 二进制 DLL 属于微软第三方组件，其版权声明与 BSD-3-Clause 许可条款全文见 [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt)。
