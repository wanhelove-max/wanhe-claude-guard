// SPDX-License-Identifier: AGPL-3.0-only
// Modified by WANHE AI on 2026-12-01 — WANHE Claude Guard v2.0.0
// Based on YOURSJEYO/claude-switcher v1.10.0 (AGPL-3.0-only); rebuilt as native Edge WebView2 host (C# 5 / .NET 4.x).
using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Security.AccessControl;
using System.Security.Principal;
using Microsoft.Win32;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

[assembly: AssemblyTitle("WANHE Claude Guard - Windows Desktop Security Workbench")]
[assembly: AssemblyProduct("WANHE Claude Guard")]
[assembly: AssemblyVersion("2.0.0.0")]
[assembly: AssemblyFileVersion("2.0.0.0")]

internal static class Program
{
    private const string Caption = "WANHE AI · Claude 防封守护";
    private const string CoreName = "claude-switch.ps1";
    private const string GuardName = "claude-bodyguard.ps1";
    private const string LockdownName = "wanhe-lockdown.ps1";
    private const string UiHtmlRel = @"ui\index.html";
    private const string PendingName = "launcher-setup.pending";

    [STAThread]
    private static int Main(string[] args)
    {
        if (args.Length != 0) return PrivilegedMain(args);
        try
        {
            if (IsAdministrator()) throw new InvalidOperationException("Open the desktop UI without elevation. It requests UAC for machine operations.");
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
            MessageBox.Show("启动失败（" + ex.GetType().Name + "）：\r\n\r\n" + ex.Message, Caption, MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    internal static readonly string MachineRoot = Path.Combine(Environment.GetFolderPath(
        Environment.SpecialFolder.CommonApplicationData), "WANHE-ClaudeGuard");
    internal static readonly string Results = Path.Combine(MachineRoot, "results");
    private static readonly SecurityIdentifier Admin = new SecurityIdentifier("S-1-5-32-544");
    private static readonly SecurityIdentifier SystemSid = new SecurityIdentifier("S-1-5-18");
    private static readonly SecurityIdentifier Users = new SecurityIdentifier("S-1-5-32-545");
    private static readonly Dictionary<string,string> Patterns = new Dictionary<string,string> {
        {"PROXY_MODE","clash-verge|flclash|sing-box|clashx|surge|wireguard|other|auto"},
        {"COUNTRY_TARGET","[A-Z]{2}"}, {"TZ_TARGET","[A-Za-z0-9 .()+_-]{1,80}"},
        {"LOCALE_TARGET","[A-Za-z]{2,3}(?:-[A-Za-z0-9]{2,8}){0,3}"}, {"PROXY_GROUP",@"[\p{L}\p{N} .()+_-]{1,100}"}
    };
    private static bool IsAdministrator()
    {
        using (var id = WindowsIdentity.GetCurrent())
            return new WindowsPrincipal(id).IsInRole(WindowsBuiltInRole.Administrator);
    }
    private static void ValidateArgs(string[] a)
    {
        if ((a.Length != 8 && a.Length != 10) || a[0] != "--privileged-op" ||
            Array.IndexOf(new[]{"lock","unlock","restore-system"},a[1]) < 0 ||
            a[2] != "--target-profile" || a[4] != "--target-sid" || a[6] != "--output-file" ||
            (a.Length == 10 && (a[8] != "--fallback-preset" || (a[9] != "" && (a[9] != "zh-CN" || a[1] != "restore-system")))))
            throw new ArgumentException("Invalid helper options.");
        if (!Regex.IsMatch(a[3], @"\A[A-Za-z]:\\") || Path.GetFullPath(a[3]) != a[3] ||
            new SecurityIdentifier(a[5]).Value != a[5] || Path.GetFullPath(a[7]) != a[7] ||
            !String.Equals(Path.GetDirectoryName(a[7]), Results, StringComparison.OrdinalIgnoreCase) ||
            !Regex.IsMatch(Path.GetFileName(a[7]), @"\A[0-9a-f]{32}\.txt\z"))
            throw new ArgumentException("Invalid helper target.");
    }
    internal static Dictionary<string,string> ParseOverrides(string source)
    {
        var result = new Dictionary<string,string>();
        foreach (var setting in Patterns)
        {
            var lines = Regex.Matches(source, @"(?m)^\$" + setting.Key + @"[ \t]*=[^\r\n]*");
            var m = lines.Count == 1 ? Regex.Match(lines[0].Value, @"\A\$" + setting.Key +
                @"[ \t]*=[ \t]*""(" + setting.Value + @")""[ \t]*(?:#[^\r\n]*)?\z") : Match.Empty;
            if (!m.Success) throw new InvalidDataException("Invalid profile setting " + setting.Key);
            result.Add(setting.Key,m.Groups[1].Value);
        }
        return result;
    }
    private static void RejectUntrusted(string path, bool dir)
    {
        if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0) throw new IOException("Unexpected reparse point.");
        FileSystemSecurity acl = dir ? (FileSystemSecurity)Directory.GetAccessControl(path) : File.GetAccessControl(path);
        var owner = acl.GetOwner(typeof(SecurityIdentifier));
        if (!owner.Equals(Admin) && !owner.Equals(SystemSid)) throw new UnauthorizedAccessException("Untrusted owner: " + path);
        foreach (FileSystemAccessRule ace in acl.GetAccessRules(true,true,typeof(SecurityIdentifier)))
            if (ace.AccessControlType == AccessControlType.Allow && !ace.IdentityReference.Equals(Admin) &&
                !ace.IdentityReference.Equals(SystemSid) && (ace.FileSystemRights &
                ~(FileSystemRights.ReadAndExecute | FileSystemRights.Synchronize)) != 0)
                throw new UnauthorizedAccessException("Administrator must migrate writable legacy storage: " + path);
    }
    private static DirectorySecurity DirectoryPolicy()
    {
        var acl = new DirectorySecurity();
        acl.SetOwner(Admin);
        acl.SetAccessRuleProtection(true,false);
        foreach (var sid in new[] {Admin,SystemSid,Users})
            acl.AddAccessRule(new FileSystemAccessRule(sid, sid.Equals(Users) ? FileSystemRights.ReadAndExecute :
                FileSystemRights.FullControl, InheritanceFlags.ContainerInherit | InheritanceFlags.ObjectInherit,
                PropagationFlags.None, AccessControlType.Allow));
        return acl;
    }
    private static void SecureDirectory(string path)
    {
        var policy = DirectoryPolicy();
        Directory.CreateDirectory(path,policy);
        RejectUntrusted(path,true);
        Directory.SetAccessControl(path,policy);
        RejectUntrusted(path,true);
        if (!Directory.GetAccessControl(path).AreAccessRulesProtected) throw new IOException("Inherited directory ACL.");
    }
    private static FileStream CreateProtectedFile(string path)
    {
        var acl = new FileSecurity();
        acl.SetOwner(Admin);
        acl.SetAccessRuleProtection(true,false);
        foreach (var sid in new[]{Admin,SystemSid,Users})
            acl.AddAccessRule(new FileSystemAccessRule(sid,sid.Equals(Users) ? FileSystemRights.ReadAndExecute :
                FileSystemRights.FullControl,AccessControlType.Allow));
        return new FileStream(path,FileMode.CreateNew,FileSystemRights.FullControl,FileShare.Read,4096,FileOptions.None,acl);
    }

    private static FileStream PinResource(string bin, string name)
    {
        byte[] embedded = ReadResource(name);
        string path = Path.Combine(bin,name);
        if (File.Exists(path)) RejectUntrusted(path,false);
        if (!File.Exists(path) || Sha256Hex(File.ReadAllBytes(path)) != Sha256Hex(embedded)) {
            string temp = Path.Combine(bin,Guid.NewGuid().ToString("N") + ".tmp");
            try {
                using (var staging = CreateProtectedFile(temp)) { staging.Write(embedded,0,embedded.Length); staging.Flush(true); }
                if (File.Exists(path)) File.Replace(temp,path,null); else File.Move(temp,path);
            } finally { if (File.Exists(temp)) File.Delete(temp); }
        }
        RejectUntrusted(path,false);
        var pin = new FileStream(path,FileMode.Open,FileAccess.Read,FileShare.Read);
        try {
            using (var sha = SHA256.Create())
                if (BitConverter.ToString(sha.ComputeHash(pin)) != Sha256Hex(embedded)) throw new IOException("Script digest mismatch.");
            return pin;
        } catch { pin.Dispose(); throw; }
    }

    private static int PrivilegedMain(string[] a)
    {
        try {
            ValidateArgs(a);
            if (!IsAdministrator()) return 5;
            VerifyInteractiveCaller(a[5]);
            using (var k = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\" + a[5]))
                if (k == null || !String.Equals(Path.GetFullPath((string)k.GetValue("ProfileImagePath")),a[3],StringComparison.OrdinalIgnoreCase))
                    throw new ArgumentException("SID/profile mismatch.");
            if ((File.GetAttributes(Path.GetDirectoryName(MachineRoot)) & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Unexpected ProgramData redirect.");
            if (!new DriveInfo(Path.GetPathRoot(MachineRoot)).DriveFormat.Equals("NTFS",StringComparison.OrdinalIgnoreCase))
                throw new IOException("Protected helper storage requires NTFS.");
            SecureDirectory(MachineRoot);
            string bin = Path.Combine(MachineRoot,"bin");
            SecureDirectory(bin);
            SecureDirectory(Results);
            using (var reply = new StreamWriter(CreateProtectedFile(a[7]),new UTF8Encoding(false))) {
                try {
                    foreach (var item in new DirectoryInfo(MachineRoot).GetFileSystemInfos()) {
                        if ((item.Attributes & FileAttributes.ReparsePoint) != 0) throw new IOException("Reparse point in machine storage.");
                        RejectUntrusted(item.FullName,(item.Attributes & FileAttributes.Directory) != 0);
                    }
                    foreach (var item in new DirectoryInfo(bin).GetFileSystemInfos()) RejectUntrusted(item.FullName,(item.Attributes & FileAttributes.Directory) != 0);
                    using (var lockdown = PinResource(bin,LockdownName))
                    using (var core = PinResource(bin,CoreName)) {
                        var ps = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe"));
                        ps.UseShellExecute = false;
                        ps.WorkingDirectory = bin;
                        ps.CreateNoWindow = true;
                        ps.RedirectStandardOutput = ps.RedirectStandardError = true;
                        ps.StandardOutputEncoding = ps.StandardErrorEncoding = Encoding.UTF8;
                        ps.EnvironmentVariables.Clear();
                        string windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
                        ps.EnvironmentVariables["SystemRoot"] = ps.EnvironmentVariables["windir"] = windows;
                        ps.EnvironmentVariables["SystemDrive"] = Path.GetPathRoot(windows).TrimEnd('\\');
                        ps.EnvironmentVariables["ProgramFiles"] = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
                        ps.EnvironmentVariables["PATH"] = Environment.SystemDirectory;
                        ps.EnvironmentVariables["PSModulePath"] = Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\Modules");
                        ps.EnvironmentVariables["ProgramData"] = Path.GetDirectoryName(MachineRoot);
                        ps.EnvironmentVariables["TEMP"] = ps.EnvironmentVariables["TMP"] = bin;
                        ps.EnvironmentVariables["USERPROFILE"] = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
                        ps.EnvironmentVariables["PSModuleAnalysisCachePath"] = Path.Combine(bin,"module-analysis.cache");
                        ps.EnvironmentVariables["LOCALAPPDATA"] = ps.EnvironmentVariables["APPDATA"] = bin;
                        if (a[1] == "unlock") {
                            ps.EnvironmentVariables["WANHE_CANCEL_UNLOCK"] = Path.Combine(a[3],".claude-switcher", Path.GetFileNameWithoutExtension(a[7]) + ".cancel-unlock");
                            using (var f = new FileStream(Path.Combine(a[3],".claude-switcher",CoreName),FileMode.Open,FileAccess.Read,FileShare.Read))
                            using (var sr = new StreamReader(f,Encoding.UTF8,true)) {
                                if (f.Length > 1024*1024) throw new InvalidDataException("Oversized profile settings.");
                                foreach (var item in ParseOverrides(sr.ReadToEnd())) ps.EnvironmentVariables["WANHE_OVERRIDE_"+item.Key] = item.Value;
                            }
                        }
                        ps.Arguments = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File " +
                            GuardForm.QuoteArg(lockdown.Name) + " " + a[1] + " -TargetProfile " + GuardForm.QuoteArg(a[3]) +
                            " -TargetSid " + a[5] + " -CoreScriptPath " + GuardForm.QuoteArg(core.Name) +
                            (a.Length == 10 && a[9] != "" ? " -FallbackPreset zh-CN" : "");
                        using (var proc = Process.Start(ps)) {
                            var stdout = proc.StandardOutput.ReadToEndAsync();
                            var stderr = proc.StandardError.ReadToEndAsync();
                            if (!proc.WaitForExit(480000)) {
                                using (var killer = Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,"taskkill.exe"),
                                    "/T /F /PID " + proc.Id) {UseShellExecute=false,CreateNoWindow=true})) { killer.WaitForExit(5000); }
                                throw new TimeoutException("Machine operation timed out. Verify the lock state.");
                            }
                            if (!Task.WaitAll(new Task[]{stdout,stderr},5000)) throw new IOException("Incomplete helper output.");
                            reply.WriteLine(stdout.Result.Trim());
                            if (!String.IsNullOrWhiteSpace(stderr.Result)) reply.WriteLine(stderr.Result.Trim());
                            return proc.ExitCode;
                        }
                    }
                } catch (Exception e) { reply.WriteLine("FAIL:" + e.Message); return 1; }
            }
        } catch { return 2; }
    }

    [System.Runtime.InteropServices.DllImport("wtsapi32.dll",CharSet=System.Runtime.InteropServices.CharSet.Unicode)]
    private static extern bool WTSQuerySessionInformation(IntPtr server,int session,int info,out IntPtr data,out int bytes);
    [System.Runtime.InteropServices.DllImport("wtsapi32.dll")]
    private static extern void WTSFreeMemory(IntPtr data);
    private static string SessionField(int info)
    {
        IntPtr data; int bytes;
        if (!WTSQuerySessionInformation(IntPtr.Zero,Process.GetCurrentProcess().SessionId,info,out data,out bytes))
            throw new UnauthorizedAccessException("Cannot identify interactive caller.");
        try { return System.Runtime.InteropServices.Marshal.PtrToStringUni(data); }
        finally { WTSFreeMemory(data); }
    }
    private static void VerifyInteractiveCaller(string sid)
    {
        var user = new NTAccount(SessionField(7),SessionField(5));
        if (user.Translate(typeof(SecurityIdentifier)).Value != sid)
            throw new UnauthorizedAccessException("Target SID must own the requesting Windows session.");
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

    internal static void AtomicWrite(string path, byte[] bytes)
    {
        string dir = Path.GetDirectoryName(path);
        if (!String.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
        string tmp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            File.WriteAllBytes(tmp, bytes);
            if (File.Exists(path))
            {
                File.Replace(tmp, path, null, true);
            }
            else
            {
                File.Move(tmp, path);
            }
        }
        finally
        {
            if (File.Exists(tmp))
            {
                try { File.Delete(tmp); } catch { }
            }
        }
    }

    private static bool SyncResourceIfChanged(string targetPath, string resourceName)
    {
        byte[] embedded = ReadResource(resourceName);
        if (!File.Exists(targetPath) || Sha256Hex(File.ReadAllBytes(targetPath)) != Sha256Hex(embedded))
        {
            AtomicWrite(targetPath, embedded);
            return true;
        }
        return false;
    }

    private static string ExtractPsVar(string scriptText, string varName)
    {
        Match m = Regex.Match(scriptText, @"(?m)^\$" + Regex.Escape(varName) + @"\s*=\s*""([^""]*)""");
        return m.Success ? m.Groups[1].Value : null;
    }

    private static string ReplacePsVar(string scriptText, string varName, string newValue)
    {
        if (String.IsNullOrEmpty(newValue) || !Regex.IsMatch(newValue, @"\A[\p{L}\p{N} ._+:/()\-]{1,128}\z")) return scriptText;
        string safe = newValue.Replace("$", "$$");
        return Regex.Replace(scriptText, @"(?m)^(\$" + Regex.Escape(varName) + @"\s*=\s*)""[^""]*""", "$1\"" + safe + "\"", RegexOptions.None);
    }

    private static void InstallOrSyncFiles(string basePath)
    {
        Directory.CreateDirectory(basePath);
        string version = Encoding.UTF8.GetString(ReadResource("VERSION")).Trim();
        string versionPath = Path.Combine(basePath, "version.txt");
        string corePath = Path.Combine(basePath, CoreName);
        string modePath = Path.Combine(basePath, "proxy-mode.txt");
        string pendingPath = Path.Combine(basePath, PendingName);

        bool coreExisted = File.Exists(corePath);
        string existingCoreText = coreExisted ? File.ReadAllText(corePath, Encoding.UTF8) : "";

        string mode = File.Exists(modePath) ? File.ReadAllText(modePath).Trim() : "";
        if (!Array.Exists(new[] { "clash-verge", "flclash", "sing-box", "clashx", "surge", "wireguard", "other", "auto" },
            delegate(string m) { return m == mode; }))
        {
            string fromOld = ExtractPsVar(existingCoreText, "PROXY_MODE");
            mode = !String.IsNullOrEmpty(fromOld) ? fromOld : DetectRunningProxy();
        }

        // Fresh install: mark pending setup so UI guides first-run configuration
        if (!coreExisted)
        {
            AtomicWrite(pendingPath, new byte[0]);
        }

        // Always sync embedded core while preserving user's saved settings (prevents old incompatible core on upgrade!)
        byte[] embeddedCoreBytes = ReadResource(CoreName);
        string targetCoreText = Encoding.UTF8.GetString(embeddedCoreBytes);
        // Strip leading BOM if GetString preserved U+FEFF so UTF8Encoding(true) writes exactly one BOM
        if (targetCoreText.Length > 0 && targetCoreText[0] == '\uFEFF')
            targetCoreText = targetCoreText.Substring(1);

        targetCoreText = ReplacePsVar(targetCoreText, "PROXY_MODE", mode);
        if (coreExisted)
        {
            foreach (string key in new[] { "COUNTRY_TARGET", "TZ_TARGET", "LOCALE_TARGET", "PROXY_GROUP" })
            {
                string prevVal = ExtractPsVar(existingCoreText, key);
                if (!String.IsNullOrEmpty(prevVal))
                    targetCoreText = ReplacePsVar(targetCoreText, key, prevVal);
            }
        }

        byte[] finalCoreBytes = new UTF8Encoding(false).GetBytes("\uFEFF" + targetCoreText);
        if (!coreExisted || Sha256Hex(File.ReadAllBytes(corePath)) != Sha256Hex(finalCoreBytes))
        {
            AtomicWrite(corePath, finalCoreBytes);
        }

        AtomicWrite(versionPath, Encoding.UTF8.GetBytes(version));
        AtomicWrite(modePath, Encoding.ASCII.GetBytes(mode));

        // Always keep WANHE v2 lockdown engine, 2s Desktop+CLI bodyguard, and modern WebView2 HTML UI up to date.
        // A changed guard hash requires restarting the task through Fix.
        SyncResourceIfChanged(Path.Combine(basePath, GuardName), GuardName);
        SyncResourceIfChanged(Path.Combine(basePath, LockdownName), LockdownName);
        SyncResourceIfChanged(Path.Combine(basePath, UiHtmlRel), "ui-index.html");
    }

    private static string DetectRunningProxy()
    {
        if (IsRunning("verge-mihomo")) return "clash-verge";
        if (IsRunning("FlClashCore")) return "flclash";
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
    private readonly string _uiHtmlUri;
    private readonly WebView2 _webView;
    private readonly JavaScriptSerializer _json = new JavaScriptSerializer();

    private readonly object _procLock = new object();
    private volatile string _pendingUnlockCancellation;
    private Process _activeChildProcess = null;
    private bool _activeIsCritical = false;

    private bool _busy = false;
    private volatile bool _lockRequested;
    private bool _envReady = false;
    private string _lockStatus = "UNKNOWN";
    private string _baselineStatus = "missing";
    private string _currentAccount = "none";
    private List<string> _archivedSlots = new List<string>();

    public GuardForm(string basePath)
    {
        _basePath = basePath;
        _corePath = Path.Combine(basePath, "claude-switch.ps1");
        _lockdownPath = Path.Combine(basePath, "wanhe-lockdown.ps1");
        _uiHtmlPath = Path.Combine(basePath, @"ui\index.html");
        _uiHtmlUri = new Uri(_uiHtmlPath).AbsoluteUri;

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
        FormClosing += OnFormClosing;
    }

    private void OnFormClosing(object sender, FormClosingEventArgs e)
    {
        CancelActiveNonCriticalProcess();
    }

    private async void OnFormLoad(object sender, EventArgs e)
    {
        try
        {
            string userDataDir = Path.Combine(_basePath, "webview2-data");
            Directory.CreateDirectory(userDataDir);
            CoreWebView2Environment env = await CoreWebView2Environment.CreateAsync(null, userDataDir);
            await _webView.EnsureCoreWebView2Async(env);
            if (IsDisposed || Disposing) return;

            _webView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
            _webView.CoreWebView2.Settings.AreDevToolsEnabled = false;
            _webView.CoreWebView2.Settings.IsStatusBarEnabled = false;

            // Strict WebView2 navigation boundary: only our exact local UI file may load inside this host!
            _webView.CoreWebView2.NavigationStarting += delegate(object s, CoreWebView2NavigationStartingEventArgs navArgs)
            {
                if (!IsTrustedUiUri(navArgs.Uri))
                {
                    navArgs.Cancel = true;
                }
            };
            _webView.CoreWebView2.NewWindowRequested += delegate(object s, CoreWebView2NewWindowRequestedEventArgs nwArgs)
            {
                nwArgs.Handled = true;
            };
            _webView.CoreWebView2.WebMessageReceived += OnWebMessageReceived;
            _webView.CoreWebView2.Navigate(_uiHtmlUri);
        }
        catch (WebView2RuntimeNotFoundException ex)
        {
            MessageBox.Show(
                "未检测到 Microsoft Edge WebView2 Evergreen 运行时。\r\n\r\n" +
                "Windows 11 默认内置；较早版本 Windows 10 请先从微软官网安装 Edge WebView2 Evergreen Runtime 后重试。\r\n\r\n详细信息：" + ex.Message,
                "WANHE AI · Claude 防封守护", MessageBoxButtons.OK, MessageBoxIcon.Error);
            Close();
        }
        catch (DllNotFoundException ex)
        {
            MessageBox.Show(
                "缺少必需的 WebView2 配套 DLL（请将完整 ZIP 解压到同一文件夹，不要单独拖出 EXE 运行）。\r\n\r\n详细信息：" + ex.Message,
                "WANHE AI · Claude 防封守护", MessageBoxButtons.OK, MessageBoxIcon.Error);
            Close();
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "界面初始化失败（" + ex.GetType().Name + "）：\r\n\r\n" + ex.Message,
                "WANHE AI · Claude 防封守护", MessageBoxButtons.OK, MessageBoxIcon.Error);
            Close();
        }
    }

    private bool IsTrustedUiUri(string candidate)
    {
        if (String.IsNullOrEmpty(candidate)) return false;
        Uri a, b;
        if (!Uri.TryCreate(candidate, UriKind.Absolute, out a)) return false;
        if (!Uri.TryCreate(_uiHtmlUri, UriKind.Absolute, out b)) return false;
        return String.Equals(a.GetLeftPart(UriPartial.Path), b.GetLeftPart(UriPartial.Path), StringComparison.OrdinalIgnoreCase);
    }

    private void PostJson(object obj)
    {
        if (IsDisposed || Disposing || !IsHandleCreated) return;
        if (InvokeRequired)
        {
            try { BeginInvoke(new Action<object>(PostJson), obj); } catch { }
            return;
        }
        try
        {
            if (!IsDisposed && _webView != null && _webView.CoreWebView2 != null)
            {
                _webView.CoreWebView2.PostWebMessageAsJson(_json.Serialize(obj));
            }
        }
        catch { }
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

    private void SendToolOutput(string text)
    {
        PostJson(new Dictionary<string, object>
        {
            { "type", "tool-output" },
            { "text", text }
        });
    }

    private void CancelActiveNonCriticalProcess()
    {
        Process toKill = null;
        lock (_procLock)
        {
            if (_activeChildProcess != null && !_activeIsCritical)
            {
                toKill = _activeChildProcess;
            }
        }
        if (toKill != null)
        {
            try { KillProcessTree(toKill.Id); } catch { }
        }
    }

    private async void OnWebMessageReceived(object sender, CoreWebView2WebMessageReceivedEventArgs e)
    {
        try
        {
            if (!IsTrustedUiUri(e.Source)) return;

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

            // Priority Emergency Lock: NEVER discard 'lock' during a long network refresh!
            if (action == "lock")
            {
                if (_lockRequested) return;
                _lockRequested = true;
                try
                {
                    while (_busy && !IsDisposed && !Disposing)
                    {
                        string cancel = _pendingUnlockCancellation;
                        if (cancel != null && !File.Exists(cancel)) File.WriteAllText(cancel, "cancel");
                        CancelActiveNonCriticalProcess();
                        await Task.Delay(100);
                    }
                    if (IsDisposed || Disposing) return;
                }
                finally { _lockRequested = false; }
                await RunLockdownCommandAsync(new[] { "lock" }, "正在启用防火墙出站锁死并清零 Claude 桌面版与 CLI 进程…");
                return;
            }

            if (_busy || _lockRequested)
            {
                SendLog("正在执行上一项操作，请稍候片刻…", "warn");
                return;
            }

            if (action == "init" || action == "refresh")
            {
                await RunRefreshAsync();
                return;
            }
            if (action == "unlock")
            {
                await RunLockdownCommandAsync(new[] { "unlock" }, "正在以锁死态安全通道执行 18 项实时核验并尝试解除防火墙锁死…");
                return;
            }
            if (action == "restore-system")
            {
                string preset = msg.ContainsKey("preset") ? Convert.ToString(msg["preset"]) : "";
                string[] args = (preset == "zh-CN")
                    ? new[] { "restore-system", "-FallbackPreset", "zh-CN" }
                    : new[] { "restore-system" };
                await RunLockdownCommandAsync(args, "正在按 4 步原子顺序执行：锁死防火墙 → 清零 Desktop/CLI → 还原系统并回读校验…");
                return;
            }
            if (action == "fix")
            {
                bool first = File.Exists(Path.Combine(_basePath, "launcher-setup.pending"));
                string cap = first ? "完成首次配置" : "一键修复环境";
                string extra = "";
                if (_baselineStatus == "unknown_preexisting")
                    extra = "\r\n\r\n提示：检测到升级前未留存原始系统基线，后续还原日常系统时将提示您手动确认目标时区/地区。";
                else if (_baselineStatus == "corrupt")
                {
                    MessageBox.Show(this, "检测到 system-baseline.json 基线文件损坏，为保护您原本的 Windows 配置，已拒绝继续修改系统。\r\n请检查或备份移除该损坏文件后重试。", cap, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }
                string prompt = "此操作将先核验/备份您的原始系统基线（时区、地区格式与全部网卡 IPv6 状态），随后按需调整时区、地区格式、关闭网卡 IPv6、刷新 DNS 缓存并注册/重启 2 秒断网急停保镖（需要 Windows 管理员授权）。" + extra + "\r\n\r\n是否继续？";
                if (MessageBox.Show(this, prompt, cap, MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return;
                await RunFixAsync(first);
                return;
            }
            if (action == "switch")
            {
                string slot = msg.ContainsKey("slot") ? Convert.ToString(msg["slot"]) : "";
                if (slot != "A" && slot != "B" && slot != "C" && slot != "D") return;
                if (_lockStatus != "UNLOCKED" || !_envReady)
                {
                    SendLog("当前处于锁死、状态未知或环境未达标状态，已禁止切换账号槽位。请先修复并通过 18 项安检后解锁。", "err");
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
                // Patch ONLY the disabled array on core side so ipReputation/key/allowOptionalFailures/logging stay 100% intact!
                object disabledObj = msg.ContainsKey("disabled") ? msg["disabled"] : new object[0];
                string arrJson = _json.Serialize(disabledObj);
                await RunCoreAndRefreshAsync(new[] { "patch-disabled-checks", arrJson }, "正在保存非关键检查开关（保留信誉源与日志设置）并触发复检…");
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
                await RunSimpleCoreAsync(new[] { "check-update" }, "正在检查 WANHE Claude Guard 发布渠道最新版本…");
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
        if (_lockRequested || IsDisposed || Disposing) return;
        _busy = true;
        SendLog("正在执行 18 项环境安全自检并核验防火墙/进程锁状态…", "info");
        try
        {
            Dictionary<string, object> payload = await Task.Run(delegate
            {
                PsResult lockRes = RunPs(_lockdownPath, new[] { "status-json" }, false, null);
                PsResult chkRes = RunPs(_corePath, new[] { "check-json" }, false, null);
                PsResult statusRes = RunPs(_corePath, new[] { "status" }, false, null);
                PsResult clientRes = RunPs(_corePath, new[] { "get-client" }, false, null);
                PsResult flRes = RunPs(_corePath, new[] { "get-flclash-controller" }, false, null);
                PsResult cfgRes = RunPs(_corePath, new[] { "get-check-config" }, false, null);

                return BuildStatePayload(lockRes, chkRes, statusRes, clientRes, flRes, cfgRes);
            });

            _lockStatus = Convert.ToString(payload["lockStatus"]);
            _envReady = Convert.ToBoolean(payload["envReady"]);
            _baselineStatus = Convert.ToString(payload["baselineStatus"]);
            _currentAccount = Convert.ToString(payload["currentAccount"]);
            _archivedSlots = new List<string>();
            if (payload["archived"] is string[])
                _archivedSlots.AddRange((string[])payload["archived"]);

            PostJson(new Dictionary<string, object>
            {
                { "type", "state" },
                { "payload", payload }
            });

            if (_lockStatus == "LOCKED")
                SendLog("已核验防火墙与 hosts 域名锁死全部生效：Claude 桌面版与 CLI 出站已切断。", "warn");
            else if (_lockStatus == "PARTIAL")
                SendLog("警告：锁死防护状态不完整，请查看主卡片提示并点击「重新完整锁死」。", "err");
            else if (_lockStatus == "UNKNOWN")
                SendLog("无法读取防火墙锁死状态，已按安全策略禁用账号切换，请重试刷新或启用锁死。", "err");
            else if (_envReady)
                SendLog("18 项环境安全自检实时通过，桌面版与 CLI 2 秒高频守卫在线。", "ok");
            else
                SendLog("检测到未通过的安检项且当前尚未开启防火墙锁死！请立即点击「立即启用防火墙锁死」或「一键修复环境」。", "err");
        }
        finally { _busy = false; }
    }

    private PsResult RunElevatedOperation(string[] args)
    {
        string profile = Directory.GetParent(_basePath).FullName;
        string output = Path.Combine(Program.Results, Guid.NewGuid().ToString("N") + ".txt");
        string sid = WindowsIdentity.GetCurrent().User.Value;
        var psi = new ProcessStartInfo(Assembly.GetExecutingAssembly().Location) {
            UseShellExecute = true, Verb = "runas", WorkingDirectory = Environment.SystemDirectory,
            Arguments = "--privileged-op " + args[0] + " --target-profile " + QuoteArg(profile) +
                " --target-sid " + sid + " --output-file " + QuoteArg(output) +
                (args.Length == 3 ? " --fallback-preset zh-CN" : "")
        };
        string cancelPath = Path.Combine(_basePath,Path.GetFileNameWithoutExtension(output) + ".cancel-unlock");
        if (args[0] == "unlock") _pendingUnlockCancellation = cancelPath;
        try {
        using (var p = Process.Start(psi)) {
            p.WaitForExit();
            var res = new PsResult { ExitCode = p.ExitCode, Output = File.Exists(output) ?
                File.ReadAllText(output).Trim() : "FAIL:Helper exited before opening its protected result file (" + p.ExitCode + ")." };
            if (res.ExitCode == 0 && args[0] == "restore-system") {
                Match m = Regex.Match(res.Output, @"(?m)^CALLER_CULTURE=([A-Za-z0-9-]{2,48})\r?$");
                if (!m.Success) throw new InvalidDataException("Machine restored. Caller culture missing.");
                var culture = System.Globalization.CultureInfo.GetCultureInfo(m.Groups[1].Value);
                var cmd = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe")) {
                    UseShellExecute = false, CreateNoWindow = true,
                    Arguments = "-NoProfile -NonInteractive -Command \"try {Set-Culture -CultureInfo $env:WANHE_RESTORE_CULTURE -ErrorAction Stop; if ((Get-ItemProperty 'HKCU:\\Control Panel\\International').LocaleName -ne $env:WANHE_RESTORE_CULTURE) {exit 1}} catch {exit 1}\""
                };
                cmd.EnvironmentVariables["WANHE_RESTORE_CULTURE"] = culture.Name;
                using (var child = Process.Start(cmd)) { child.WaitForExit(); if (child.ExitCode != 0)
                    return new PsResult { ExitCode = 1, Output = "FAIL:Machine restored. Caller HKCU culture verification failed." }; }
            }
            return res;
        }
        } finally {
            if (args[0] == "unlock") {
                _pendingUnlockCancellation = null;
                try { File.Delete(cancelPath); } catch (IOException) {}
            }
        }
    }

    private async Task RunLockdownCommandAsync(string[] args, string banner)
    {
        _busy = true;
        SendLog(banner, "info");
        try
        {
            PsResult res = await Task.Run(delegate { return RunElevatedOperation(args); });
            string outLine = LastNonEmptyLine(res.Output);
            SendLog(String.IsNullOrEmpty(outLine) ? "操作已完成。" : outLine, res.ExitCode == 0 ? "ok" : "err");
        }
        finally { _busy = false; }
        await RunRefreshAsync();
    }

    private async Task RunFixAsync(bool firstSetup)
    {
        _busy = true;
        SendLog("正在核验/捕获原始系统基线，请留意 Windows 管理员 UAC 授权窗口…", "info");
        try
        {
            PsResult res = await Task.Run(delegate
            {
                PsResult bRes = RunPs(_lockdownPath, new[] { "backup-baseline" }, true, null);
                if (bRes.ExitCode != 0)
                {
                    return new PsResult { ExitCode = 1, Output = "FAIL:原始系统基线备份失败，已中止修改 Windows 系统：" + LastNonEmptyLine(bRes.Output) };
                }
                return RunPs(_corePath, new[] { firstSetup ? "first-setup" : "fix" }, true, null);
            });
            string summary = SummarizeFixOutput(res.Output);
            SendLog(summary, res.ExitCode == 0 ? "ok" : "err");
        }
        finally { _busy = false; }
        await RunRefreshAsync();
    }

    private static string SummarizeFixOutput(string output)
    {
        if (String.IsNullOrWhiteSpace(output)) return "环境修复流程结束。";
        string[] lines = output.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
        foreach (string ln in lines)
        {
            string t = ln.Trim();
            if (t.StartsWith("FAIL:") || t.StartsWith("FIX:FAIL:")) return t;
        }
        return lines[lines.Length - 1].Trim();
    }

    private async Task RunSwitchAsync(string slot)
    {
        _busy = true;
        SendLog("正在对独立账号 " + slot + " 执行核心实时安检复核与桌面数据卷原子交换…", "info");
        try
        {
            PsResult res = await Task.Run(delegate { return RunPs(_corePath, new[] { "switch", slot }, true, null); });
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
            PsResult res = await Task.Run(delegate { return RunPs(_corePath, args, false, null); });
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
            PsResult res = await Task.Run(delegate { return RunPs(_corePath, args, false, null); });
            string outText = String.IsNullOrWhiteSpace(res.Output) ? "执行结束。" : res.Output.Replace("\r\n", " | ").Replace("\n", " | ");
            SendLog(outText, res.ExitCode == 0 ? "ok" : "warn");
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
                PsResult res = await Task.Run(delegate { return RunPs(_corePath, new[] { cmd }, false, null); });
                SendToolOutput(String.IsNullOrEmpty(res.Output) ? "未返回内容。" : res.Output);
            }
            finally { _busy = false; }
            return;
        }
        if (cmd == "set-region")
        {
            _busy = true;
            SendLog("正在探测当前出口国家并重锁时区与地区格式…", "info");
            try
            {
                PsResult res = await Task.Run(delegate { return RunPs(_corePath, new[] { "set-region" }, true, null); });
                string outText = String.IsNullOrEmpty(res.Output) ? "已完成出口国家自适应。" : res.Output;
                SendToolOutput(outText);
                SendLog(LastNonEmptyLine(outText), res.ExitCode == 0 ? "ok" : "err");
            }
            finally { _busy = false; }
            await RunRefreshAsync();
            return;
        }
        if (cmd == "open-safe")
        {
            if (_lockStatus != "UNLOCKED" || !_envReady)
            {
                string msg = "FAIL:当前处于锁死或环境未达标状态，已拒绝启动一次性隔离浏览器（请先修复并通过 18 项安检后解锁）。";
                SendToolOutput(msg);
                SendLog(msg, "err");
                return;
            }
            string url = PromptText("一次性隔离浏览器", "请输入完整 https:// 链接（关闭窗口后会话立即销毁）：", "https://claude.ai/");
            if (String.IsNullOrWhiteSpace(url))
            {
                SendToolOutput("已取消打开一次性隔离浏览器。");
                return;
            }
            _busy = true;
            try
            {
                PsResult res = await Task.Run(delegate { return RunPs(_corePath, new[] { "open-safe", url.Trim() }, false, null); });
                string outText = String.IsNullOrEmpty(res.Output) ? "执行结束。" : res.Output;
                SendToolOutput(outText);
                SendLog(LastNonEmptyLine(outText), res.ExitCode == 0 ? "ok" : "err");
            }
            finally { _busy = false; }
            return;
        }
        if (cmd == "snapshot-export")
        {
            var exportable = new List<string>();
            foreach (string s in _archivedSlots)
            {
                if (s != _currentAccount) exportable.Add(s);
            }
            if (exportable.Count == 0)
            {
                string msg = "当前没有可导出的非活跃已归档槽位（请先归档至少两个槽位，或切换到其他槽位后再导出目标槽位）。";
                SendToolOutput(msg);
                SendLog(msg, "warn");
                return;
            }
            SnapshotDialogResult dlg = ShowSnapshotDialog(true, exportable.ToArray());
            if (dlg == null)
            {
                SendToolOutput("已取消导出加密快照。");
                return;
            }
            _busy = true;
            SendLog("正在加密导出账号槽位 " + dlg.Slot + " 到 " + Path.GetFileName(dlg.FilePath) + " …", "info");
            try
            {
                PsResult res = await Task.Run(delegate
                {
                    return RunPs(_corePath, new[] { "snapshot-export", dlg.Slot, dlg.FilePath, "--password-stdin" }, true, dlg.Password + "\n");
                });
                string outText = String.IsNullOrEmpty(res.Output) ? "导出结束。" : res.Output;
                SendToolOutput(outText);
                SendLog(LastNonEmptyLine(outText), res.ExitCode == 0 ? "ok" : "err");
            }
            finally { _busy = false; }
            return;
        }
        if (cmd == "snapshot-import")
        {
            var emptySlots = new List<string>();
            foreach (string s in new[] { "A", "B", "C", "D" })
            {
                if (!_archivedSlots.Contains(s) && s != _currentAccount) emptySlots.Add(s);
            }
            if (emptySlots.Count == 0)
            {
                string msg = "A–D 四个槽位均已占用，无空闲槽位可供导入（拒绝覆盖现有账号）。";
                SendToolOutput(msg);
                SendLog(msg, "warn");
                return;
            }
            SnapshotDialogResult dlg = ShowSnapshotDialog(false, emptySlots.ToArray());
            if (dlg == null)
            {
                SendToolOutput("已取消导入加密快照。");
                return;
            }
            _busy = true;
            SendLog("正在解密并校验导入快照到空闲槽位 " + dlg.Slot + " …", "info");
            try
            {
                PsResult res = await Task.Run(delegate
                {
                    return RunPs(_corePath, new[] { "snapshot-import", dlg.FilePath, dlg.Slot, "--password-stdin" }, true, dlg.Password + "\n");
                });
                string outText = String.IsNullOrEmpty(res.Output) ? "导入结束。" : res.Output;
                SendToolOutput(outText);
                SendLog(LastNonEmptyLine(outText), res.ExitCode == 0 ? "ok" : "err");
            }
            finally { _busy = false; }
            await RunRefreshAsync();
            return;
        }
        SendToolOutput("未知工具指令：" + cmd);
    }

    private sealed class SnapshotDialogResult
    {
        public string Slot;
        public string FilePath;
        public string Password;
    }

    private SnapshotDialogResult ShowSnapshotDialog(bool isExport, string[] slots)
    {
        using (var f = new Form())
        {
            f.Text = isExport ? "导出加密账号快照 (.csnap)" : "导入加密账号快照 (.csnap)";
            f.Width = 480;
            f.Height = isExport ? 320 : 270;
            f.FormBorderStyle = FormBorderStyle.FixedDialog;
            f.StartPosition = FormStartPosition.CenterParent;
            f.MaximizeBox = false;
            f.MinimizeBox = false;

            var lblSlot = new Label { Left = 18, Top = 14, Width = 420, Text = isExport ? "选择要导出的非活跃已归档槽位（桌面版数据卷）：" : "选择接收导入的空闲槽位（必须与快照内槽位一致）：" };
            var cbSlot = new ComboBox { Left = 18, Top = 36, Width = 140, DropDownStyle = ComboBoxStyle.DropDownList };
            foreach (string s in slots) cbSlot.Items.Add(s);
            cbSlot.SelectedIndex = 0;

            var lblFile = new Label { Left = 18, Top = 70, Width = 420, Text = isExport ? "导出保存路径 (.csnap)：" : "选择要导入的 .csnap 文件：" };
            var tbFile = new TextBox { Left = 18, Top = 92, Width = 335, ReadOnly = true };
            var btnBrowse = new Button { Left = 360, Top = 90, Width = 86, Height = 25, Text = "浏览…" };
            btnBrowse.Click += delegate
            {
                if (isExport)
                {
                    using (var sfd = new SaveFileDialog())
                    {
                        sfd.Filter = "Claude 加密快照|*.csnap";
                        sfd.DefaultExt = ".csnap";
                        sfd.FileName = "account-" + Convert.ToString(cbSlot.SelectedItem) + ".csnap";
                        if (sfd.ShowDialog(f) == DialogResult.OK) tbFile.Text = sfd.FileName;
                    }
                }
                else
                {
                    using (var ofd = new OpenFileDialog())
                    {
                        ofd.Filter = "Claude 加密快照|*.csnap";
                        if (ofd.ShowDialog(f) == DialogResult.OK) tbFile.Text = ofd.FileName;
                    }
                }
            };

            var lblPwd = new Label { Left = 18, Top = 126, Width = 420, Text = isExport ? "设置加密密码（至少 8 位）：" : "输入快照解密密码：" };
            var tbPwd = new TextBox { Left = 18, Top = 148, Width = 428, UseSystemPasswordChar = true };

            TextBox tbConfirm = null;
            int btnTop = 190;
            if (isExport)
            {
                var lblConfirm = new Label { Left = 18, Top = 180, Width = 420, Text = "再次确认密码：" };
                tbConfirm = new TextBox { Left = 18, Top = 202, Width = 428, UseSystemPasswordChar = true };
                f.Controls.AddRange(new Control[] { lblConfirm, tbConfirm });
                btnTop = 240;
            }

            var ok = new Button { Text = isExport ? "开始导出" : "开始导入", Left = 266, Top = btnTop, Width = 86, Height = 28 };
            var cancel = new Button { Text = "取消", Left = 360, Top = btnTop, Width = 86, Height = 28, DialogResult = DialogResult.Cancel };
            SnapshotDialogResult res = null;
            ok.Click += delegate
            {
                if (String.IsNullOrWhiteSpace(tbFile.Text))
                {
                    MessageBox.Show(f, "请先选择 .csnap 文件路径。", f.Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }
                if (isExport && tbPwd.Text.Length < 8)
                {
                    MessageBox.Show(f, "导出加密密码至少需要 8 位字符。", f.Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }
                if (!isExport && tbPwd.Text.Length == 0)
                {
                    MessageBox.Show(f, "请输入快照密码。", f.Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }
                if (isExport && tbConfirm != null && tbPwd.Text != tbConfirm.Text)
                {
                    MessageBox.Show(f, "两次输入的密码不一致。", f.Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }
                res = new SnapshotDialogResult
                {
                    Slot = Convert.ToString(cbSlot.SelectedItem),
                    FilePath = tbFile.Text.Trim(),
                    Password = tbPwd.Text
                };
                f.DialogResult = DialogResult.OK;
                f.Close();
            };

            f.Controls.AddRange(new Control[] { lblSlot, cbSlot, lblFile, tbFile, btnBrowse, lblPwd, tbPwd, ok, cancel });
            f.AcceptButton = ok;
            f.CancelButton = cancel;
            return f.ShowDialog(this) == DialogResult.OK ? res : null;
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
        PsResult lockRes, PsResult chkRes, PsResult statusRes, PsResult clientRes, PsResult flRes, PsResult cfgRes)
    {
        // Fail-safe defaults: NEVER assume unlocked or healthy if status script fails to parse!
        string lockStatus = "UNKNOWN";
        bool locked = false;
        string baselineStatus = "missing";
        string baselineText = "未能读取系统基线状态";
        string cliCoverageMode = "unknown";
        bool desktopCovered = false;
        bool cliNativeCovered = false;
        bool firewallProfilesOn = false;
        var degradedReasons = new List<object>();

        try
        {
            if (lockRes.ExitCode == 0 && !String.IsNullOrWhiteSpace(lockRes.Output))
            {
                string jsonLine = FindLastJsonLine(lockRes.Output);
                if (!String.IsNullOrEmpty(jsonLine))
                {
                    var lobj = _json.Deserialize<Dictionary<string, object>>(jsonLine);
                    if (lobj != null)
                    {
                        if (lobj.ContainsKey("lockStatus")) lockStatus = Convert.ToString(lobj["lockStatus"]);
                        if (lobj.ContainsKey("locked")) locked = Convert.ToBoolean(lobj["locked"]);
                        if (lobj.ContainsKey("baselineStatus")) baselineStatus = Convert.ToString(lobj["baselineStatus"]);
                        if (lobj.ContainsKey("baselineText")) baselineText = Convert.ToString(lobj["baselineText"]);
                        if (lobj.ContainsKey("cliCoverageMode")) cliCoverageMode = Convert.ToString(lobj["cliCoverageMode"]);
                        if (lobj.ContainsKey("desktopCovered")) desktopCovered = Convert.ToBoolean(lobj["desktopCovered"]);
                        if (lobj.ContainsKey("cliNativeCovered")) cliNativeCovered = Convert.ToBoolean(lobj["cliNativeCovered"]);
                        if (lobj.ContainsKey("firewallProfilesOn")) firewallProfilesOn = Convert.ToBoolean(lobj["firewallProfilesOn"]);
                        if (lobj.ContainsKey("degradedReasons") && lobj["degradedReasons"] is IEnumerable && !(lobj["degradedReasons"] is string))
                        {
                            foreach (object item in (IEnumerable)lobj["degradedReasons"]) degradedReasons.Add(Convert.ToString(item));
                        }
                    }
                }
            }
        }
        catch { lockStatus = "UNKNOWN"; }

        // Parse single atomic structured audit JSON from check-json (eliminates last-check.txt race & exit-code mismatch!)
        string[] names = new[] {
            "代理内核","TUN网卡","出口IP","IP一致","时区","地区","IPv6","DNS","WebRTC",
            "保镖","规则置顶","客户端语言","ASN属性","生态可达性","IP纯净度","IP代理标记","IP机房属性","IP黑名单"
        };
        var parsedMap = new Dictionary<string, Dictionary<string, object>>();
        bool envReady = false;
        string auditId = "";
        try
        {
            string chkJsonLine = FindLastJsonLine(chkRes.Output);
            if (!String.IsNullOrEmpty(chkJsonLine))
            {
                var cobj = _json.Deserialize<Dictionary<string, object>>(chkJsonLine);
                if (cobj != null)
                {
                    if (cobj.ContainsKey("auditId")) auditId = Convert.ToString(cobj["auditId"]);
                    bool okFlag = cobj.ContainsKey("ok") && cobj["ok"] is bool && (bool)cobj["ok"];
                    envReady = okFlag && (chkRes.ExitCode == 0);
                    if (cobj.ContainsKey("checks") && cobj["checks"] is IEnumerable && !(cobj["checks"] is string))
                    {
                        foreach (object item in (IEnumerable)cobj["checks"])
                        {
                            var row = item as Dictionary<string, object>;
                            if (row == null || !row.ContainsKey("name")) continue;
                            string nm = Convert.ToString(row["name"]);
                            string st = row.ContainsKey("state") ? Convert.ToString(row["state"]) : "fail";
                            string dt = row.ContainsKey("detail") ? Convert.ToString(row["detail"]) : "";
                            if (st != "ok" && st != "warn" && st != "skip") st = "fail";
                            if (parsedMap.ContainsKey(nm) || st == "fail" || Array.IndexOf(names, nm) < 0) envReady = false;
                            parsedMap[nm] = new Dictionary<string, object> { { "name", nm }, { "state", st }, { "detail", dt } };
                        }
                    }
                }
            }
        }
        catch { envReady = false; }

        if (parsedMap.Count != names.Length) envReady = false;
        var checksList = new List<object>();
        foreach (string n in names)
        {
            if (parsedMap.ContainsKey(n)) checksList.Add(parsedMap[n]);
            else checksList.Add(new Dictionary<string, object> { { "name", n }, { "state", "fail" }, { "detail", "安检结果缺失，请点击重新安检" } });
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

        string flclashPort = "";
        foreach (string line in flRes.Output.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries))
        {
            if (line.StartsWith("controller=") || line.StartsWith("port="))
            {
                string val = line.Substring(line.IndexOf('=') + 1).Trim();
                if (!String.Equals(val, "auto", StringComparison.OrdinalIgnoreCase)) flclashPort = val;
            }
        }

        // Handle .NET Framework JavaScriptSerializer returning ArrayList (IEnumerable) instead of object[]!
        var disabledRules = new List<object>();
        try
        {
            string cfgJsonLine = FindLastJsonLine(cfgRes.Output);
            if (!String.IsNullOrEmpty(cfgJsonLine))
            {
                var cobj = _json.Deserialize<Dictionary<string, object>>(cfgJsonLine);
                if (cobj != null && cobj.ContainsKey("disabled") && cobj["disabled"] is IEnumerable && !(cobj["disabled"] is string))
                {
                    foreach (object item in (IEnumerable)cobj["disabled"])
                        disabledRules.Add(Convert.ToString(item));
                }
            }
        }
        catch { }

        bool firstSetupPending = File.Exists(Path.Combine(_basePath, "launcher-setup.pending"));

        return new Dictionary<string, object>
        {
            { "loading", false },
            { "auditId", auditId },
            { "lockStatus", lockStatus },
            { "locked", locked },
            { "envReady", envReady },
            { "firewallProfilesOn", firewallProfilesOn },
            { "desktopCovered", desktopCovered },
            { "cliNativeCovered", cliNativeCovered },
            { "cliCoverageMode", cliCoverageMode },
            { "degradedReasons", degradedReasons.ToArray() },
            { "firstSetupPending", firstSetupPending },
            { "currentAccount", currentAcc },
            { "archived", archived.ToArray() },
            { "accMeta", accMeta },
            { "proxyMode", proxyMode },
            { "flclashPort", flclashPort },
            { "baselineStatus", baselineStatus },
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

    // Exact Win32 CommandLineToArgvW quoting: only double backslashes immediately preceding '"' or closing quote.
    internal static string QuoteArg(string arg)
    {
        if (String.IsNullOrEmpty(arg)) return "\"\"";
        bool needsQuotes = false;
        for (int i = 0; i < arg.Length; i++)
        {
            char c = arg[i];
            if (c == ' ' || c == '\t' || c == '"' || c == '\n' || c == '\r') { needsQuotes = true; break; }
        }
        if (!needsQuotes) return arg;
        var sb = new StringBuilder();
        sb.Append('"');
        int backslashes = 0;
        for (int i = 0; i < arg.Length; i++)
        {
            char c = arg[i];
            if (c == '\\')
            {
                backslashes++;
            }
            else if (c == '"')
            {
                sb.Append('\\', backslashes * 2 + 1);
                sb.Append('"');
                backslashes = 0;
            }
            else
            {
                if (backslashes > 0) { sb.Append('\\', backslashes); backslashes = 0; }
                sb.Append(c);
            }
        }
        if (backslashes > 0) sb.Append('\\', backslashes * 2);
        sb.Append('"');
        return sb.ToString();
    }

    private static void KillProcessTree(int pid)
    {
        try
        {
            var psi = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "taskkill.exe"), "/T /F /PID " + pid)
            {
                UseShellExecute = false,
                CreateNoWindow = true
            };
            using (Process tk = Process.Start(psi))
            {
                if (tk != null) tk.WaitForExit(3000);
            }
        }
        catch { }
    }

    private PsResult RunPs(string scriptPath, string[] args, bool isCritical, string stdinText)
    {
        if (_lockRequested && !isCritical) return new PsResult { ExitCode = 1, Output = "检测已取消" };
        string psExe = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        // Run the assembly resource in the caller token. Profile .ps1 files supply settings only.
        string resource = scriptPath == _corePath ? "claude-switch.ps1" :
            scriptPath == _lockdownPath ? "wanhe-lockdown.ps1" : null;
        if (resource == null) throw new InvalidOperationException("Unexpected script.");
        const string loader = @"$ErrorActionPreference='Stop'
$__wanheAsm=[Reflection.Assembly]::LoadFrom($env:WANHE_HOST_ASSEMBLY)
$__wanheRdr=New-Object IO.StreamReader($__wanheAsm.GetManifestResourceStream($env:WANHE_HOST_RESOURCE))
try { $__wanheSb=[scriptblock]::Create($__wanheRdr.ReadToEnd()) } finally { $__wanheRdr.Dispose() }
$__wanheArgs=@((ConvertFrom-Json -InputObject $env:WANHE_HOST_ARGS) | ForEach-Object { $_ })
& $__wanheSb @__wanheArgs
exit $LASTEXITCODE";
        var psi = new ProcessStartInfo(psExe, "-NoLogo -NoProfile -ExecutionPolicy Bypass -EncodedCommand " +
            Convert.ToBase64String(Encoding.Unicode.GetBytes(loader)))
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardInput = (stdinText != null),
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            StandardOutputEncoding = Encoding.UTF8,
            StandardErrorEncoding = Encoding.UTF8
        };
        psi.EnvironmentVariables["WANHE_HOST_ASSEMBLY"] = Assembly.GetExecutingAssembly().Location;
        psi.EnvironmentVariables["WANHE_HOST_RESOURCE"] = resource;
        psi.EnvironmentVariables["WANHE_HOST_ARGS"] = _json.Serialize(args);
        foreach (var key in new[]{"WANHE_LOCKED_AUDIT","WANHE_TARGET_PROFILE","WANHE_CALLER_SID"})
            psi.EnvironmentVariables.Remove(key);
        if (resource == "claude-switch.ps1") {
            foreach (var setting in Program.ParseOverrides(File.ReadAllText(_corePath,Encoding.UTF8)))
                psi.EnvironmentVariables["WANHE_OVERRIDE_" + setting.Key] = setting.Value;
        }
        using (Process p = Process.Start(psi))
        {
            lock (_procLock) { _activeChildProcess = p; _activeIsCritical = isCritical; }
            try
            {
                if (stdinText != null)
                {
                    p.StandardInput.Write(stdinText);
                    p.StandardInput.Flush();
                    p.StandardInput.Close();
                }
                Task<string> so = p.StandardOutput.ReadToEndAsync();
                Task<string> se = p.StandardError.ReadToEndAsync();
                if (!p.WaitForExit(isCritical ? 600000 : 180000))
                {
                    KillProcessTree(p.Id);
                    return new PsResult { ExitCode = 1, Output = "操作超时，已终止子进程树，请重试。" };
                }
                Task.WaitAll(new Task[] { so, se }, 5000);
                string outStr = so.IsCompleted ? so.Result : "";
                string errStr = se.IsCompleted ? se.Result : "";
                return new PsResult
                {
                    ExitCode = p.ExitCode,
                    Output = (outStr + "\r\n" + errStr).Trim()
                };
            }
            finally
            {
                lock (_procLock)
                {
                    if (_activeChildProcess == p)
                    {
                        _activeChildProcess = null;
                        _activeIsCritical = false;
                    }
                }
            }
        }
    }

    private static string FindLastJsonLine(string text)
    {
        if (String.IsNullOrWhiteSpace(text)) return "";
        string[] lines = text.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
        for (int i = lines.Length - 1; i >= 0; i--)
        {
            string t = lines[i].Trim();
            if (t.StartsWith("{") && t.EndsWith("}")) return t;
        }
        return "";
    }

    private static string LastNonEmptyLine(string text)
    {
        if (String.IsNullOrWhiteSpace(text)) return "";
        string[] lines = text.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
        return lines.Length > 0 ? lines[lines.Length - 1].Trim() : "";
    }
}
