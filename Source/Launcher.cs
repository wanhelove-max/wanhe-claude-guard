// SPDX-License-Identifier: AGPL-3.0-only
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: AssemblyTitle("WANHE Claude Guard - Windows Launcher")]
[assembly: AssemblyProduct("WANHE Claude Guard")]
[assembly: AssemblyVersion("1.10.0.0")]

internal static class Launcher
{
    private const string Caption = "WANHE Claude 防封守护";
    private const string CoreName = "claude-switch.ps1";
    private const string UiName = "SwitcherUI.ps1";
    private const string GuardName = "claude-bodyguard.ps1";
    private const string PendingName = "launcher-setup.pending";
    private static readonly string[] Scripts = { CoreName, UiName, GuardName };

    [STAThread]
    private static int Main()
    {
        try
        {
            Application.EnableVisualStyles();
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
                    MessageBox.Show("WANHE Claude 防封守护已在运行中，按 Alt+Tab 可切回主窗口。", Caption,
                        MessageBoxButtons.OK, MessageBoxIcon.Information);
                    return 0;
                }

                try
                {
                    InstallOrSyncFiles(basePath);
                    return RunWindow(basePath);
                }
                finally { mutex.ReleaseMutex(); }
            }
        }
        catch (Exception error)
        {
            MessageBox.Show("启动失败。\r\n\r\n" + error.Message, Caption,
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static string MutexName(string basePath)
    {
        using (var hash = SHA256.Create())
        {
            byte[] bytes = Encoding.UTF8.GetBytes(basePath.ToUpperInvariant());
            return @"Local\ClaudeSwitcher." + BitConverter.ToString(hash.ComputeHash(bytes));
        }
    }

    private static string ComputeSha256(byte[] data)
    {
        using (var sha = SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(data));
    }

    private static void InstallOrSyncFiles(string basePath)
    {
        string version = Encoding.UTF8.GetString(ReadResource("VERSION")).Trim();
        string versionPath = Path.Combine(basePath, "version.txt");
        string installedVersion = File.Exists(versionPath) ? File.ReadAllText(versionPath).Trim() : "";

        int present = Array.FindAll(Scripts, name => File.Exists(Path.Combine(basePath, name))).Length;
        if (present == Scripts.Length)
        {
            // When core version matches, sync our redesigned UI script cleanly without touching user data or core scripts.
            if (installedVersion == version)
            {
                string uiPath = Path.Combine(basePath, UiName);
                byte[] embeddedUi = ReadResource(UiName);
                if (ComputeSha256(File.ReadAllBytes(uiPath)) != ComputeSha256(embeddedUi))
                {
                    string backup = uiPath + ".pre-wanhe.bak";
                    if (!File.Exists(backup)) File.Copy(uiPath, backup, false);
                    string tmp = uiPath + "." + Guid.NewGuid().ToString("N") + ".tmp";
                    try
                    {
                        File.WriteAllBytes(tmp, embeddedUi);
                        File.Copy(tmp, uiPath, true);
                    }
                    finally
                    {
                        if (File.Exists(tmp)) File.Delete(tmp);
                    }
                }
            }
            return;
        }

        if ((installedVersion.Length != 0 && installedVersion != version) ||
            (present != 0 && installedVersion.Length == 0))
        {
            throw new InvalidOperationException("已有的切换器文件不完整，且版本与此包不匹配。请用原版本补齐程序文件。");
        }

        Directory.CreateDirectory(basePath);
        var created = new List<string>();
        string modePath = Path.Combine(basePath, "proxy-mode.txt");
        string corePath = Path.Combine(basePath, CoreName);
        string mode = File.Exists(modePath) ? File.ReadAllText(modePath).Trim() : "";
        if (mode.Length == 0 && File.Exists(corePath))
        {
            var configured = System.Text.RegularExpressions.Regex.Match(File.ReadAllText(corePath),
                "(?m)^\\$PROXY_MODE\\s*=\\s*\"([a-z-]+)\"");
            if (configured.Success) mode = configured.Groups[1].Value;
        }
        if (!Array.Exists(new[] { "clash-verge", "flclash", "sing-box", "clashx", "surge", "wireguard", "other", "auto" },
            knownMode => knownMode == mode))
            mode = DetectRunningProxy();

        try
        {
            if (present == 0 && installedVersion.Length == 0)
                WriteIfMissing(Path.Combine(basePath, PendingName), new byte[0], created);
            WriteIfMissing(versionPath, Encoding.UTF8.GetBytes(version), created);
            WriteIfMissing(modePath, Encoding.ASCII.GetBytes(mode), created);

            foreach (string name in Scripts)
            {
                string path = Path.Combine(basePath, name);
                if (File.Exists(path)) continue;

                byte[] payload = ReadResource(name);
                if (name == CoreName)
                {
                    string text = Encoding.UTF8.GetString(payload);
                    payload = Encoding.UTF8.GetBytes(text.Replace(
                        "$PROXY_MODE = \"clash-verge\"", "$PROXY_MODE = \"" + mode + "\""));
                }
                WriteIfMissing(path, payload, created);
            }
        }
        catch
        {
            for (int i = created.Count - 1; i >= 0; i--)
            {
                try { File.Delete(created[i]); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
            throw;
        }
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
        Process[] processes = Process.GetProcessesByName(name);
        foreach (Process process in processes) process.Dispose();
        return processes.Length != 0;
    }

    private static byte[] ReadResource(string name)
    {
        using (var source = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
        {
            if (source == null) throw new InvalidDataException("安装包缺少文件 " + name);
            using (var buffer = new MemoryStream())
            {
                source.CopyTo(buffer);
                return buffer.ToArray();
            }
        }
    }

    private static void WriteIfMissing(string path, byte[] bytes, List<string> created)
    {
        if (File.Exists(path)) return;
        string temporary = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            File.WriteAllBytes(temporary, bytes);
            File.Move(temporary, path);
            created.Add(path);
        }
        finally
        {
            if (File.Exists(temporary)) File.Delete(temporary);
        }
    }

    private static int RunWindow(string basePath)
    {
        string powershell = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        string ui = Path.Combine(basePath, UiName);
        var launch = new ProcessStartInfo(powershell,
            "-NoLogo -NoProfile -NonInteractive -STA -ExecutionPolicy Bypass -File \"" + ui + "\"")
        {
            WorkingDirectory = basePath,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardError = true,
            RedirectStandardOutput = true
        };
        using (Process process = Process.Start(launch))
        {
            Task<string> stderr = process.StandardError.ReadToEndAsync();
            Task<string> stdout = process.StandardOutput.ReadToEndAsync();
            process.WaitForExit();
            Task.WaitAll(stderr, stdout);
            if (process.ExitCode != 0)
            {
                string detail = (stderr.Result + stdout.Result).Trim();
                if (detail.Length > 450) detail = detail.Substring(0, 450) + "…";
                throw new InvalidOperationException(detail.Length == 0 ?
                    "窗口进程退出，错误码 " + process.ExitCode : detail);
            }
            return 0;
        }
    }
}
