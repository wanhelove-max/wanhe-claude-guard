# WANHE AI · Claude 防封守护 v2.0（现代 WebView2 桌面安全工作台）

[![Release](https://img.shields.io/badge/Release-v2.0.0-10B981?style=flat-square)](https://github.com/wanhelove-max/wanhe-claude-guard/releases/tag/v2.0.0)
[![License: AGPL-3.0-only](https://img.shields.io/badge/License-AGPL--3.0--only-09090B?style=flat-square)](LICENSE)
[![Platform: Windows x64](https://img.shields.io/badge/Platform-Windows%2010%2F11%20WebView2-2563EB?style=flat-square)](#一键下载与校验)
[![官网教程页](https://img.shields.io/badge/图文教程与下载-ai.wanhe.info-09090B?style=flat-square)](https://ai.wanhe.info/tools/claude-guard/)

> **v2.0 重大架构升级**：彻底告别老旧 WPF 表单，升级为与 `https://ai.wanhe.info/` 同源的 **现代 Edge WebView2 桌面工作台（支持浅色/暗夜一键切换）**；新增 **Claude 桌面版 + Claude Code CLI 防火墙 0 毫秒硬锁死**、**2 秒高频全家族进程守卫** 与 **4 步原子「先断连锁死 → 再一键安全还原日常系统」**。  
> 📖 **完整保姆级图文上手教程**：**[https://ai.wanhe.info/tools/claude-guard/#tutorial](https://ai.wanhe.info/tools/claude-guard/#tutorial)**

### 浅色工作态（默认，与 WANHE AI 独立站同源）
![WANHE Claude 防封守护 v2.0 浅色工作态](assets/ui-light-v2.png)

### 暗夜模式 · 防火墙硬锁死态（Claude 桌面版 + Claude Code CLI 双目标阻断）
![WANHE Claude 防封守护 v2.0 暗夜锁死态](assets/ui-dark-locked-v2.png)

---

## 一、v2.0 解决的 3 大真痛点

1. **内核防火墙级硬锁死（同时覆盖 Claude Desktop + Claude Code CLI）**：
   - 环境不达标或用户切回日常模式时，自动写入专用 Windows Defender 防火墙出站拦截规则组 `WANHE-ClaudeGuard-Lockdown` + Hosts 域级熔断保护块；
   - **哪怕手滑双击 Claude 图标，或在终端/VS Code 误敲 `claude`，0 毫秒彻底阻断出站，一个数据包都不会发往 Anthropic！**
2. **2 秒高频全家族进程急停守卫**：
   - 将原版 10 秒轮询提速至 **2 秒**，并在 Windows 端补齐对 **Claude Code CLI**（Native `claude.exe` 及 Node/Bun 运行的 `@anthropic-ai/claude-code`）的精准检测与强杀。
3. **4 步原子「断连并还原日常系统」**：
   - 首次修改系统前自动备份原始系统基线（`system-baseline.json`：中国标准时间、`zh-CN` 地区格式、原本开启的网卡 IPv6 名单）；
   - 一键还原时严格执行：**① 先启用防火墙硬锁死 → ② 清零全部 Desktop/CLI 进程并核验 0 残留 → ③ 安全还原原始时区/地区/IPv6/DNS → ④ 保持锁死防误触**。

---

## 二、一键下载与校验

- 📦 **Windows x64 一键解压即用包（含 WebView2 桌面端 + 完整源码 + LICENSE）**：  
  👉 **[WANHE-ClaudeGuard-2.0.0-Windows.zip (742.8 KB)](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v2.0.0/WANHE-ClaudeGuard-2.0.0-Windows.zip)**
- 📖 **保姆级图文安装、锁死与还原教程**：[https://ai.wanhe.info/tools/claude-guard/#tutorial](https://ai.wanhe.info/tools/claude-guard/#tutorial)
- 🍎 **macOS / Linux 原生版**：前往上游原项目 [YOURSJEYO/claude-switcher Releases](https://github.com/YOURSJEYO/claude-switcher/releases/latest)

### SHA-256 完整校验码
```text
bf7c9db7c24e68920bcce06193d967154553590b7115f025d541af24377a6ce3  WANHE-ClaudeGuard-2.0.0-Windows.zip
c84a30c6b6df92ca212c2d54b203708c61e5ba1667533f774df23dcd6141af7c  WANHE-ClaudeGuard.exe
```

---

## 三、软硬结合防封生态
- ⚡ **[免费在线测速 / FingerprintJS / WebRTC 体检](https://ai.wanhe.info/tools/network-check/)**
- 📡 **[专治机房 IP 与频繁漂移的独享静态家宽 (¥299/月) & 预调软路由](https://ai.wanhe.info/network-env/)**
- 🛡️ **[Claude Pro / Max 高存活独享稳号 & KYC 协助](https://ai.wanhe.info/p/claude-pro-max/)**

<p align="left">
  <img src="assets/wechat-qr.png" alt="WANHE AI 微信专属客服二维码" width="168" />
</p>

---

## 四、开源许可与上游致谢（GNU AGPL-3.0-only）
- 本项目基于开源项目 **[YOURSJEYO/claude-switcher](https://github.com/YOURSJEYO/claude-switcher) v1.10.0**（GNU AGPL-3.0-only）重构为现代 Edge WebView2 桌面端，并新增 `wanhe-lockdown.ps1` 防火墙硬锁死与 4 步原子安全还原引擎及 2 秒全家族守卫。
- 本项目完整遵循 **GNU AGPL-3.0-only** 协议开源发布（全文见 [LICENSE](LICENSE)）。
