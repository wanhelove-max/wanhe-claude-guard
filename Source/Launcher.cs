// SPDX-License-Identifier: AGPL-3.0-only
// WANHE Claude Guard v2.0 — Native Windows Edge WebView2 Desktop Host (C# 5 / .NET 4.x)
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

[assembly: AssemblyTitle("WANHE Claude Guard - Windows Desktop Security Workbench")]
[assembly: AssemblyProduct("WANHE Claude Guard")]
[assembly: AssemblyVersion("2.0.0.0")]

internal static class Program
{
    private const string Caption = "WANHE AI · Claude 防封守护";
    private const string CoreName = "claude-switch.ps1";
    private const string GuardName = "claude-bodyguard.ps1";
    private const string LockdownName = "wanhe-lockdown.ps1";
    private const string UiHtmlRel = @"ui\index.html";
    private const string PendingName = "launcher-setup.pending";

    [STAThread]
    private static int Main()
    {
        try
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            string profile = Environment.GetEnvironmentVariable("USERPROFILE");
            if (String.IsNullOrWhiteSpace(profile))
                throw new InvalidOperationException("Windows 没有返回当前用户目录。");
            string basePath = Path.GetFullPath(Path.Combine(profile, ".claude-switcher"));

            using (var mutex = new Mutex(false, MutexName(basePath)))
            {
                bool acquired;
                try { acquired = mutex.WaitOne(0); }
                catch (AbandonedMutexException) { acquired = true; }

                if (!acquired)
                {
                    MessageBox.Show("WANHE Claude 防封守护已在运行中，请按 Alt+Tab 切回主窗口。", Caption,
                        MessageBoxButtons.OK, MessageBoxIcon.Information);
                    return 0;
                }

                try
                {
                    InstallOrSyncFiles(basePath);
                    Application.Run(new GuardForm(basePath));
                    return 0;
                }
                finally { mutex.ReleaseMutex(); }
            }
        }
        catch (Exception ex)
        {
            MessageBox.Show("启动失败：\r\n\r\n" + ex.Message, Caption, MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static string MutexName(string basePath)
    {
        using (var sha = SHA256.Create())
        {
            byte[] bytes = Encoding.UTF8.GetBytes(basePath.ToUpperInvariant());
            return @"Local\WANHEClaudeGuard." + BitConverter.ToString(sha.ComputeHash(bytes));
        }
    }

    private static string Sha256Hex(byte[] data)
    {
        using (var sha = SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(data));
    }

    private static byte[] ReadResource(string name)
    {
        using (var src = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
        {
            if (src == null) throw new InvalidDataException("安装包缺少内嵌资源：" + name);
            using (var ms = new MemoryStream())
            {
                src.CopyTo(ms);
                return ms.ToArray();
            }
        }
    }

    private static void AtomicWrite(string path, byte[] bytes)
    {
        string dir = Path.GetDirectoryName(path);
        if (!String.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
        string tmp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            File.WriteAllBytes(tmp, bytes);
            File.Copy(tmp, path, true);
        }
        finally
        {
            if (File.Exists(tmp)) File.Delete(tmp);
        }
    }

    private static void SyncResourceIfChanged(string targetPath, string resourceName)
    {
        byte[] embedded = ReadResource(resourceName);
        if (!File.Exists(targetPath) || Sha256Hex(File.ReadAllBytes(targetPath)) != Sha256Hex(embedded))
        {
            AtomicWrite(targetPath, embedded);
        }
    }

    private static void InstallOrSyncFiles(string basePath)
    {
        Directory.CreateDirectory(basePath);
        string version = Encoding.UTF8.GetString(ReadResource("VERSION")).Trim();
        string versionPath = Path.Combine(basePath, "version.txt");
        string corePath = Path.Combine(basePath, CoreName);
        string modePath = Path.Combine(basePath, "proxy-mode.txt");

        string mode = File.Exists(modePath) ? File.ReadAllText(modePath).Trim() : "";
        if (!Array.Exists(new[] { "clash-verge", "flclash", "sing-box", "clashx", "surge", "wireguard", "other", "auto" },
            delegate(string m) { return m == mode; }))
        {
            mode = DetectRunningProxy();
        }

        if (!File.Exists(corePath))
        {
            if (!File.Exists(versionPath))
                AtomicWrite(Path.Combine(basePath, PendingName), new byte[0]);
            AtomicWrite(versionPath, Encoding.UTF8.GetBytes(version));
            AtomicWrite(modePath, Encoding.ASCII.GetBytes(mode));

            byte[] coreBytes = ReadResource(CoreName);
            string coreText = Encoding.UTF8.GetString(coreBytes);
            coreBytes = Encoding.UTF8.GetBytes(coreText.Replace("$PROXY_MODE = \"clash-verge\"", "$PROXY_MODE = \"" + mode + "\""));
            AtomicWrite(corePath, coreBytes);
        }
        else if (!File.Exists(versionPath))
        {
            AtomicWrite(versionPath, Encoding.UTF8.GetBytes(version));
        }

        // Always keep WANHE v2 lockdown engine, 2s Desktop+CLI bodyguard, and modern WebView2 HTML UI up to date.
        SyncResourceIfChanged(Path.Combine(basePath, GuardName), GuardName);
        SyncResourceIfChanged(Path.Combine(basePath, LockdownName), LockdownName);
        SyncResourceIfChanged(Path.Combine(basePath, UiHtmlRel), "ui-index.html");
    }

    private static string DetectRunningProxy()
    {
        if (IsRunning("verge-mihomo")) return "clash-verge";
        if (IsRunning("FlClash") || IsRunning("FlClashCore")) return "flclash";
        if (IsRunning("sing-box")) return "sing-box";
        if (IsRunning("ClashX")) return "clashx";
        if (IsRunning("Surge")) return "surge";
        return "auto";
    }

    private static bool IsRunning(string name)
    {
        Process[] list = Process.GetProcessesByName(name);
        foreach (Process p in list) p.Dispose();
        return list.Length > 0;
    }
}

internal sealed class GuardForm : Form
{
    private readonly string _basePath;
    private readonly string _corePath;
    private readonly string _lockdownPath;
    private readonly string _uiHtmlPath;
    private readonly WebView2 _webView;
    private readonly JavaScriptSerializer _json = new JavaScriptSerializer();
    private bool _busy = false;
    private bool _envReady = false;
    private bool _locked = false;

    public GuardForm(string basePath)
    {
        _basePath = basePath;
        _corePath = Path.Combine(basePath, "claude-switch.ps1");
        _lockdownPath = Path.Combine(basePath, "wanhe-lockdown.ps1");
        _uiHtmlPath = Path.Combine(basePath, @"ui\index.html");

        Text = "WANHE AI · Claude 防封守护 v2.0";
        Width = 1280;
        Height = 900;
        MinimumSize = new Size(1020, 720);
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Color.FromArgb(250, 250, 250);

        _webView = new WebView2();
        _webView.Dock = DockStyle.Fill;
        Controls.Add(_webView);

        Load += OnFormLoad;
    }

    private async void OnFormLoad(object sender, EventArgs e)
    {
        try
        {
            string userDataDir = Path.Combine(_basePath, "webview2-data");
            Directory.CreateDirectory(userDataDir);
            CoreWebView2Environment env = await CoreWebView2Environment.CreateAsync(null, userDataDir);
            await _webView.EnsureCoreWebView2Async(env);
            _webView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
            _webView.CoreWebView2.Settings.AreDevToolsEnabled = false;
            _webView.CoreWebView2.Settings.IsStatusBarEnabled = false;
            _webView.CoreWebView2.WebMessageReceived += OnWebMessageReceived;
            _webView.CoreWebView2.Navigate(new Uri(_uiHtmlPath).AbsoluteUri);
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "未检测到可用的 Microsoft Edge WebView2 运行时。\r\n\r\n详细信息：" + ex.Message +
                "\r\n\r\n请从微软官网安装 Edge WebView2 Evergreen Runtime 后重试。",
                "WANHE AI · Claude 防封守护", MessageBoxButtons.OK, MessageBoxIcon.Error);
            Close();
        }
    }

    private void PostJson(object obj)
    {
        if (InvokeRequired)
        {
            BeginInvoke(new Action<object>(PostJson), obj);
            return;
        }
        if (_webView != null && _webView.CoreWebView2 != null)
        {
            _webView.CoreWebView2.PostWebMessageAsJson(_json.Serialize(obj));
        }
    }

    private void SendLog(string text, string kind)
    {
        PostJson(new Dictionary<string, object>
        {
            { "type", "log" },
            { "text", text },
            { "kind", kind }
        });
    }

    private async void OnWebMessageReceived(object sender, CoreWebView2WebMessageReceivedEventArgs e)
    {
        try
        {
            Dictionary<string, object> msg = _json.Deserialize<Dictionary<string, object>>(e.WebMessageAsJson);
            string action = msg != null && msg.ContainsKey("action") ? Convert.ToString(msg["action"]) : "";
            if (String.IsNullOrEmpty(action)) return;

            if (action == "open-url")
            {
                string url = msg.ContainsKey("url") ? Convert.ToString(msg["url"]) : "";
                if (url.StartsWith("https://ai.wanhe.info/", StringComparison.OrdinalIgnoreCase) ||
                    url.StartsWith("https://github.com/wanhelove-max/", StringComparison.OrdinalIgnoreCase))
                {
                    Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
                }
                return;
            }

            if (_busy)
            {
                SendLog("正在执行上一项操作，请稍候片刻…", "warn");
                return;
            }

            if (action == "init" || action == "refresh")
            {
                await RunRefreshAsync();
                return;
            }
            if (action == "lock")
            {
                await RunLockdownCommandAsync("lock", "正在启用防火墙出站锁死并清零 Claude 桌面版与 CLI 进程…");
                return;
            }
            if (action == "unlock")
            {
                await RunLockdownCommandAsync("unlock", "正在执行 18 项硬性安检复核并尝试解除防火墙锁死…");
                return;
            }
            if (action == "restore-system")
            {
                await RunLockdownCommandAsync("restore-system", "正在按 4 步原子顺序执行：锁死防火墙 → 清零 Desktop/CLI → 还原系统基线…");
                return;
            }
            if (action == "fix")
            {
                bool first = File.Exists(Path.Combine(_basePath, "launcher-setup.pending"));
                string cap = first ? "完成首次配置" : "一键修复环境";
                string prompt = "此操作将先自动备份您的原始系统基线（时区、地区格式与 IPv6 网卡），随后按需调整时区、关闭网卡 IPv6、清理 DNS 缓存并启用 2 秒断网急停保镖（需要 Windows 管理员授权）。是否继续？";
                if (MessageBox.Show(this, prompt, cap, MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return;
                await RunFixAsync(first);
                return;
            }
            if (action == "switch")
            {
                string slot = msg.ContainsKey("slot") ? Convert.ToString(msg["slot"]) : "";
                if (slot != "A" && slot != "B" && slot != "C" && slot != "D") return;
                if (_locked || !_envReady)
                {
                    SendLog("当前处于锁死或环境未达标状态，已禁止切换账号槽位。请先修复并通过 18 项安检后解锁。", "err");
                    return;
                }
                await RunSwitchAsync(slot);
                return;
            }
            if (action == "set-client")
            {
                string client = msg.ContainsKey("client") ? Convert.ToString(msg["client"]) : "";
                if (!String.IsNullOrEmpty(client))
                    await RunCoreAndRefreshAsync(new[] { "set-client", client }, "正在切换代理客户端为 " + client + " …");
                return;
            }
            if (action == "set-flclash-controller")
            {
                string port = msg.ContainsKey("port") ? Convert.ToString(msg["port"]) : "auto";
                await RunCoreAndRefreshAsync(new[] { "set-flclash-controller", port }, "正在更新 FlClash 控制端口设置…");
                return;
            }
            if (action == "set-check-config")
            {
                object disabledObj = msg.ContainsKey("disabled") ? msg["disabled"] : new object[0];
                string cfgJson = _json.Serialize(new Dictionary<string, object>
                {
                    { "disabled", disabledObj },
                    { "allowOptionalFailures", false },
                    { "logging", true }
                });
                await RunCoreAndRefreshAsync(new[] { "set-check-config", cfgJson }, "正在保存安检规则配置并触发全量复检…");
                return;
            }
            if (action == "export-diagnostics")
            {
                using (var dlg = new SaveFileDialog())
                {
                    dlg.Title = "导出脱敏诊断日志";
                    dlg.FileName = "wanhe-claude-guard-diagnostics.zip";
                    dlg.Filter = "ZIP 压缩包|*.zip";
                    if (dlg.ShowDialog(this) != DialogResult.OK) return;
                    await RunSimpleCoreAsync(new[] { "export-diagnostics", dlg.FileName }, "正在导出脱敏诊断日志…");
                }
                return;
            }
            if (action == "check-update")
            {
                await RunSimpleCoreAsync(new[] { "check-update" }, "正在检查核心脚本版本…");
                return;
            }
            if (action == "tool")
            {
                string cmd = msg.ContainsKey("command") ? Convert.ToString(msg["command"]) : "";
                await RunToolkitCommandAsync(cmd);
            }
        }
        catch (Exception ex)
        {
            SendLog("操作异常：" + ex.Message, "err");
        }
    }

    private async Task RunRefreshAsync()
    {
        _busy = true;
        SendLog("正在执行 18 项环境安全自检并核验防火墙/进程锁状态…", "info");
        try
        {
            Dictionary<string, object> payload = await Task.Run(delegate
            {
                // Auto-capture baseline safely if not yet saved
                RunPs(_lockdownPath, new[] { "backup-baseline" });
                PsResult lockRes = RunPs(_lockdownPath, new[] { "status-json" });
                PsResult chkRes = RunPs(_corePath, new[] { "checkdetail" });
                string lastCheckPath = Path.Combine(_basePath, "last-check.txt");
                string checksRaw = File.Exists(lastCheckPath) ? File.ReadAllText(lastCheckPath, Encoding.UTF8) : "";
                PsResult statusRes = RunPs(_corePath, new[] { "status" });
                PsResult clientRes = RunPs(_corePath, new[] { "get-client" });
                PsResult cfgRes = RunPs(_corePath, new[] { "get-check-config" });

                return BuildStatePayload(lockRes, chkRes, checksRaw, statusRes, clientRes, cfgRes);
            });

            _locked = Convert.ToBoolean(payload["locked"]);
            _envReady = Convert.ToBoolean(payload["envReady"]);

            PostJson(new Dictionary<string, object>
            {
                { "type", "state" },
                { "payload", payload }
            });

            if (_locked)
                SendLog("当前处于防火墙硬锁死状态：Claude 桌面版与 Claude Code CLI 出站已全部切断。", "warn");
            else if (_envReady)
                SendLog("18 项环境安全自检通过，Claude 桌面版与 CLI 2 秒高频守卫在线。", "ok");
            else
                SendLog("检测到未通过的硬性防泄漏项！建议点击「一键修复环境」或立即启用防火墙锁死。", "err");
        }
        finally { _busy = false; }
    }

    private async Task RunLockdownCommandAsync(string subCmd, string banner)
    {
        _busy = true;
        SendLog(banner, "info");
        try
        {
            PsResult res = await Task.Run(delegate { return RunPs(_lockdownPath, new[] { subCmd }); });
            string outLine = LastNonEmptyLine(res.Output);
            SendLog(String.IsNullOrEmpty(outLine) ? "操作已完成。" : outLine, res.ExitCode == 0 ? "ok" : "err");
        }
        finally { _busy = false; }
        await RunRefreshAsync();
    }

    private async Task RunFixAsync(bool firstSetup)
    {
        _busy = true;
        SendLog("已自动备份原始系统基线，请留意 Windows 管理员 UAC 授权窗口…", "info");
        try
        {
            PsResult res = await Task.Run(delegate
            {
                RunPs(_lockdownPath, new[] { "backup-baseline" });
                return RunPs(_corePath, new[] { firstSetup ? "first-setup" : "fix" });
            });
            string outLine = LastNonEmptyLine(res.Output);
            SendLog(String.IsNullOrEmpty(outLine) ? "环境修复流程结束。" : outLine, res.ExitCode == 0 ? "ok" : "warn");
        }
        finally { _busy = false; }
        await RunRefreshAsync();
    }

    private async Task RunSwitchAsync(string slot)
    {
        _busy = true;
        SendLog("正在对独立账号 " + slot + " 执行切换前复检与快照卷原子交换…", "info");
        try
        {
            PsResult res = await Task.Run(delegate { return RunPs(_corePath, new[] { "switch", slot }); });
            string outLine = LastNonEmptyLine(res.Output);
            SendLog(String.IsNullOrEmpty(outLine) ? ("独立账号 " + slot + " 切换完成。") : outLine, res.ExitCode == 0 ? "ok" : "err");
        }
        finally { _busy = false; }
        await RunRefreshAsync();
    }

    private async Task RunCoreAndRefreshAsync(string[] args, string banner)
    {
        _busy = true;
        SendLog(banner, "info");
        try
        {
            PsResult res = await Task.Run(delegate { return RunPs(_corePath, args); });
            string outLine = LastNonEmptyLine(res.Output);
            SendLog(String.IsNullOrEmpty(outLine) ? "设置已更新。" : outLine, res.ExitCode == 0 ? "ok" : "err");
        }
        finally { _busy = false; }
        await RunRefreshAsync();
    }

    private async Task RunSimpleCoreAsync(string[] args, string banner)
    {
        _busy = true;
        SendLog(banner, "info");
        try
        {
            PsResult res = await Task.Run(delegate { return RunPs(_corePath, args); });
            string outLine = LastNonEmptyLine(res.Output);
            SendLog(String.IsNullOrEmpty(outLine) ? "执行结束。" : outLine, res.ExitCode == 0 ? "ok" : "warn");
        }
        finally { _busy = false; }
    }

    private async Task RunToolkitCommandAsync(string cmd)
    {
        if (cmd == "fingerprint" || cmd == "cli-info")
        {
            _busy = true;
            try
            {
                PsResult res = await Task.Run(delegate { return RunPs(_corePath, new[] { cmd }); });
                PostJson(new Dictionary<string, object>
                {
                    { "type", "tool-output" },
                    { "text", String.IsNullOrEmpty(res.Output) ? "未返回内容。" : res.Output }
                });
            }
            finally { _busy = false; }
            return;
        }
        if (cmd == "set-region")
        {
            await RunCoreAndRefreshAsync(new[] { "set-region" }, "正在探测当前出口国家并重锁时区与地区格式…");
            return;
        }
        if (cmd == "open-safe")
        {
            string url = PromptText("一次性隔离浏览器", "请输入完整 https:// 链接（关闭窗口后会话立即销毁）：", "https://claude.ai/");
            if (String.IsNullOrWhiteSpace(url)) return;
            await RunSimpleCoreAsync(new[] { "open-safe", url.Trim() }, "正在拉起一次性无痕隔离浏览器…");
            return;
        }
        if (cmd == "snapshot-export" || cmd == "snapshot-import")
        {
            MessageBox.Show(this, "请在安全工作台先完成至少一次账号归档后，通过命令行或导出向导操作 .csnap 加密快照。\r\n命令参考：claude-switch.ps1 " + cmd,
                "加密快照迁移", MessageBoxButtons.OK, MessageBoxIcon.Information);
        }
    }

    private string PromptText(string title, string label, string defaultValue)
    {
        using (var f = new Form())
        {
            f.Text = title; f.Width = 460; f.Height = 165;
            f.FormBorderStyle = FormBorderStyle.FixedDialog;
            f.StartPosition = FormStartPosition.CenterParent;
            f.MaximizeBox = false; f.MinimizeBox = false;
            var lbl = new Label { Left = 16, Top = 14, Width = 410, Text = label };
            var tb = new TextBox { Left = 16, Top = 42, Width = 410, Text = defaultValue };
            var ok = new Button { Text = "隔离打开", Left = 250, Top = 82, Width = 84, DialogResult = DialogResult.OK };
            var cancel = new Button { Text = "取消", Left = 342, Top = 82, Width = 84, DialogResult = DialogResult.Cancel };
            f.Controls.AddRange(new Control[] { lbl, tb, ok, cancel });
            f.AcceptButton = ok; f.CancelButton = cancel;
            return f.ShowDialog(this) == DialogResult.OK ? tb.Text : "";
        }
    }

    private Dictionary<string, object> BuildStatePayload(
        PsResult lockRes, PsResult chkRes, string checksRaw, PsResult statusRes, PsResult clientRes, PsResult cfgRes)
    {
        bool locked = false;
        string baselineText = "尚未捕获（首次修复前将自动备份）";
        try
        {
            if (!String.IsNullOrWhiteSpace(lockRes.Output))
            {
                string jsonLine = LastNonEmptyLine(lockRes.Output);
                var lobj = _json.Deserialize<Dictionary<string, object>>(jsonLine);
                if (lobj != null)
                {
                    if (lobj.ContainsKey("locked")) locked = Convert.ToBoolean(lobj["locked"]);
                    if (lobj.ContainsKey("baselineText")) baselineText = Convert.ToString(lobj["baselineText"]);
                }
            }
        }
        catch { }

        string[] names = new[] {
            "代理内核","TUN网卡","出口IP","IP一致","时区","地区","IPv6","DNS","WebRTC",
            "保镖","规则置顶","客户端语言","ASN属性","生态可达性","IP纯净度","IP代理标记","IP机房属性","IP黑名单"
        };
        var parsedMap = new Dictionary<string, Dictionary<string, object>>();
        foreach (string line in checksRaw.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries))
        {
            int eq = line.IndexOf('=');
            if (eq <= 0) continue;
            string k = line.Substring(0, eq).Trim();
            string v = line.Substring(eq + 1);
            int col = v.IndexOf(':');
            string st = col >= 0 ? v.Substring(0, col).Trim() : v.Trim();
            string dt = col >= 0 ? v.Substring(col + 1).Trim() : "";
            if (st != "ok" && st != "warn" && st != "skip") st = "fail";
            parsedMap[k] = new Dictionary<string, object> { { "name", k }, { "state", st }, { "detail", dt } };
        }
        var checksList = new List<object>();
        foreach (string n in names)
        {
            if (parsedMap.ContainsKey(n)) checksList.Add(parsedMap[n]);
            else checksList.Add(new Dictionary<string, object> { { "name", n }, { "state", "fail" }, { "detail", "尚未完成首次环境配置" } });
        }

        string currentAcc = "none";
        var archived = new List<string>();
        var accMeta = new Dictionary<string, object>();
        foreach (string tok in statusRes.Output.Split(new[] { ' ', '\r', '\n', '\t' }, StringSplitOptions.RemoveEmptyEntries))
        {
            int eq = tok.IndexOf('=');
            if (eq <= 0) continue;
            string k = tok.Substring(0, eq);
            string v = tok.Substring(eq + 1);
            if (k == "current") currentAcc = v;
            else if (k == "accounts" && v != "none")
            {
                foreach (string s in v.Split(','))
                    if (s == "A" || s == "B" || s == "C" || s == "D") archived.Add(s);
            }
            else if (k.StartsWith("acc") && k.Length == 4)
            {
                accMeta[k.Substring(3)] = v;
            }
        }

        string proxyMode = "clash-verge";
        foreach (string line in clientRes.Output.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries))
        {
            if (line.StartsWith("client=")) proxyMode = line.Substring(7).Trim();
        }

        var disabledRules = new List<object>();
        try
        {
            if (!String.IsNullOrWhiteSpace(cfgRes.Output))
            {
                var cobj = _json.Deserialize<Dictionary<string, object>>(cfgRes.Output);
                if (cobj != null && cobj.ContainsKey("disabled") && cobj["disabled"] is object[])
                {
                    foreach (object item in (object[])cobj["disabled"]) disabledRules.Add(item);
                }
            }
        }
        catch { }

        return new Dictionary<string, object>
        {
            { "locked", locked },
            { "envReady", chkRes.ExitCode == 0 },
            { "currentAccount", currentAcc },
            { "archived", archived.ToArray() },
            { "accMeta", accMeta },
            { "proxyMode", proxyMode },
            { "baseline", baselineText },
            { "disabledRules", disabledRules.ToArray() },
            { "checks", checksList.ToArray() }
        };
    }

    private sealed class PsResult
    {
        public int ExitCode;
        public string Output;
    }

    private static string QuoteArg(string arg)
    {
        if (String.IsNullOrEmpty(arg)) return "\"\"";
        if (arg.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return arg;
        return "\"" + arg.Replace("\\", "\\\\").Replace("\"", "\\\"") + "\"";
    }

    private static PsResult RunPs(string scriptPath, string[] args)
    {
        string psExe = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        var sb = new StringBuilder("-NoLogo -NoProfile -ExecutionPolicy Bypass -File ");
        sb.Append(QuoteArg(scriptPath));
        foreach (string a in args)
        {
            sb.Append(' ').Append(QuoteArg(a));
        }
        var psi = new ProcessStartInfo(psExe, sb.ToString())
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            StandardOutputEncoding = Encoding.UTF8,
            StandardErrorEncoding = Encoding.UTF8
        };
        using (Process p = Process.Start(psi))
        {
            Task<string> so = p.StandardOutput.ReadToEndAsync();
            Task<string> se = p.StandardError.ReadToEndAsync();
            if (!p.WaitForExit(180000))
            {
                try { p.Kill(); } catch { }
                return new PsResult { ExitCode = 1, Output = "操作超时，请重试。" };
            }
            Task.WaitAll(so, se);
            return new PsResult
            {
                ExitCode = p.ExitCode,
                Output = (so.Result + "\r\n" + se.Result).Trim()
            };
        }
    }

    private static string LastNonEmptyLine(string text)
    {
        if (String.IsNullOrWhiteSpace(text)) return "";
        string[] lines = text.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
        return lines.Length > 0 ? lines[lines.Length - 1].Trim() : "";
    }
}
