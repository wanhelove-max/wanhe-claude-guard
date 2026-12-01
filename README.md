# WANHE://GUARD — Claude 防封安全审计与隔离终端 (Windows 一键版)

[![Release](https://img.shields.io/badge/Release-v1.10.0--wanhe.1-00E58B?style=flat-square)](https://github.com/wanhelove-max/wanhe-claude-guard/releases/tag/v1.10.0-wanhe.1)
[![License: AGPL-3.0-only](https://img.shields.io/badge/License-AGPL--3.0--only-00D4FF?style=flat-square)](LICENSE)
[![Platform: Windows](https://img.shields.io/badge/Platform-Windows%2010%2F11-18181b?style=flat-square)](#一键下载与校验)
[![官网工具页](https://img.shields.io/badge/官网工具页-ai.wanhe.info-09090b?style=flat-square)](https://ai.wanhe.info/tools/claude-guard/)

> **Fail-Closed（故障阻断）桌面级 Claude 防封安全控制台**：把真实 IP 泄漏、IPv6 旁路、DNS 明文泄漏、WebRTC 泄露与代理暴毙断连拦截在 Claude 启动之前。  
> **100% 本地离线运行 · 源码全公开 · 零云端上报** ｜ 官网免费工具专题：[https://ai.wanhe.info/tools/claude-guard/](https://ai.wanhe.info/tools/claude-guard/)

![WANHE Claude 防封安全终端实拍预览](assets/ui-preview.png)

---

## 一、核心防封能力（18 项系统级探针 + 断网急停 + 4 槽位物理隔离）

1. **18 项启动前硬性安检（Block-on-Fail）**：
   - 自动核查 `0x01` 代理内核、`0x02` TUN 网卡、`0x03` 出口国家、`0x04` 48h 出口 IP 漂移、`0x05` 时区、`0x06` 地区格式、`0x07` IPv6 旁路、`0x08` Fake-IP DNS、`0x09` RFC 5389 多节点 STUN WebRTC 交叉探测、`0x0A` 断网急停保镖、`0x0B` 生态置顶规则、`0x0C` 客户端语言、`0x0D` ASN 属性、`0x0E` Claude 生态可达性及 4 项可选 IP 信誉检测。
   - **硬性安全项未通过时直接阻断拉起**，彻底避免因误操作漏出真实 IP 握手包。
2. **10 秒巡检 Kill-Switch 断网急停保镖**：
   - 后台守护进程持续监测代理内核 × TUN 虚拟网卡双因子，隧道一旦掉线即在秒级温和熔断受保护进程。
3. **A / B / C / D 物理快照隔离槽位（VAULT::0xA–0xD）**：
   - 独立隔离每个账号的设备指纹、本地状态与登录态，告别登出重登引起的认证风控；支持 `.csnap` 加密快照跨机迁移。
4. **黑客终端级 WPF 控制台重设计**：
   - 全新纯黑极客终端（`#05070A` + `#00FF9C` / `#00D4FF`）双列 18 项实时探针矩阵，一屏看全所有状态，支持 `Clash Verge / FlClash / sing-box / ClashX / Surge / WireGuard`。

---

## 二、一键下载与校验

- 📦 **Windows 一键版直链下载（含 `WANHE-ClaudeGuard.exe` + 完整 `Source/` 源码 + `LICENSE`）**：  
  👉 **[WANHE-ClaudeGuard-1.10.0-Windows.zip (264.2 KB)](https://github.com/wanhelove-max/wanhe-claude-guard/releases/download/v1.10.0-wanhe.1/WANHE-ClaudeGuard-1.10.0-Windows.zip)**
- 🍎 **macOS / Linux 用户**：请前往上游原项目 [YOURSJEYO/claude-switcher Releases](https://github.com/YOURSJEYO/claude-switcher/releases/latest) 获取 SwiftUI / GTK 原生安装包。
- 🌐 **网页端免安装快速测速与指纹体检**：[https://ai.wanhe.info/tools/network-check/](https://ai.wanhe.info/tools/network-check/)

### SHA-256 完整校验码
```text
bfd9e610ac1c165058d359bba610888e98b7f06eee50d952492acf7effc96303  WANHE-ClaudeGuard-1.10.0-Windows.zip
1c71b9b9d45dbe52ce70d435a187fb7afd030fb0f3113b335866dbd6ce94e328  WANHE-ClaudeGuard.exe
```

> **Windows SmartScreen 提示说明**：本单文件 EXE 由公开源码通过 Windows 自带 `.NET Framework csc.exe` 编译，无商业代码签名证书，首次双击可能弹出 SmartScreen 提醒。您可核对上方 `SHA-256`，或直接运行仓库内 `Source/Build.ps1` 一键自行从源码编译。

---

## 三、工具检测出「机房 IP / IP 漂移」怎么办？

本地桌面工具解决的是**本机防漏 IP、时区错乱、代理掉线急停与多号隔离**；若检测出你的出口 IP 本身属于千人共享机房段或频繁漂移，建议同步配齐纯净源头环境：
- 🛡️ **[Claude Pro / Max 高存活独享稳号 & KYC 协助](https://ai.wanhe.info/p/claude-pro-max/)**
- 📡 **[专治 Claude 封号的独享静态家宽 (¥299/月) & 预调软路由直连](https://ai.wanhe.info/network-env/)**
- 🔌 **[零封号多模型统一 API 中转 (¥29 起，原生 Anthropic 协议)](https://ai.wanhe.info/p/api-relay-credits/)**

<p align="left">
  <img src="assets/wechat-qr.png" alt="WANHE AI 微信专属顾问二维码" width="168" />
</p>

---

## 四、开源许可证与上游致谢（GNU AGPL-3.0-only）

- 本项目基于开源项目 **[YOURSJEYO/claude-switcher](https://github.com/YOURSJEYO/claude-switcher) v1.10.0**（GNU AGPL-3.0-only）进行 Windows WPF 界面重构与一键启动优化，原核心安全脚本（`claude-switch.ps1`、`claude-bodyguard.ps1`）及上游备份（`*.upstream`）完整保留于 `Source/windows/`。
- 本修改版同样完全遵循 **GNU Affero General Public License v3.0 (AGPL-3.0-only)** 开源发布，许可证全文见 [LICENSE](LICENSE)。
- 仅限合规环境下的个人/团队账号安全管理与防护，请遵守相关平台服务条款；本工具免费开源发布，不构成账号永不被限制的保证。
