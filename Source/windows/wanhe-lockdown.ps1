# SPDX-License-Identifier: AGPL-3.0-only
# WANHE Claude Guard v2.0 — Kernel Firewall Lockdown (Desktop + Claude Code CLI) & 4-Step Atomic Safe OS Restore
param(
    [Parameter(Position = 0)][string]$Command = 'status-json',
    [switch]$Elevated
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$BASE = Join-Path $env:USERPROFILE '.claude-switcher'
$CORE = Join-Path $BASE 'claude-switch.ps1'
$BASELINE_FILE = Join-Path $BASE 'system-baseline.json'
$LOCK_STATE_FILE = Join-Path $BASE 'lockdown.state'
$LOG_FILE = Join-Path $BASE 'lockdown.log'
$FW_GROUP = 'WANHE-ClaudeGuard-Lockdown'
$HOSTS_FILE = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$HOSTS_BEGIN = '# WANHE-CLAUDE-GUARD-LOCK:BEGIN'
$HOSTS_END   = '# WANHE-CLAUDE-GUARD-LOCK:END'
$BLOCKED_DOMAINS = @(
    'claude.ai', 'www.claude.ai', 'api.anthropic.com', 'console.anthropic.com',
    'statsig.anthropic.com', 'a-api.anthropic.com', 'servd-anthropic-website.b-cdn.net'
)

New-Item -ItemType Directory -Force -Path $BASE | Out-Null

function Write-GuardLog([string]$Msg) {
    try {
        "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Msg" | Out-File -Append -Encoding utf8 $LOG_FILE
    } catch {}
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-SelfElevated([string]$Cmd) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", $Cmd, '-Elevated')
    $tmpOut = Join-Path $env:TEMP ("wanhe-guard-" + [Guid]::NewGuid().ToString('N') + ".txt")
    $wrapper = Join-Path $env:TEMP ("wanhe-guard-elev-" + [Guid]::NewGuid().ToString('N') + ".ps1")
    $utf8Bom = New-Object System.Text.UTF8Encoding($true)
    $body = @"
`$ErrorActionPreference = 'Continue'
try {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File '$($PSCommandPath.Replace("'","''"))' '$Cmd' -Elevated *>&1 | Out-File -FilePath '$($tmpOut.Replace("'","''"))' -Encoding utf8
    exit `$LASTEXITCODE
} catch {
    "FAIL:`$(`$_.Exception.Message)" | Out-File -FilePath '$($tmpOut.Replace("'","''"))' -Encoding utf8
    exit 1
}
"@
    [IO.File]::WriteAllText($wrapper, $body, $utf8Bom)
    try {
        $proc = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$wrapper`""
        $outText = if (Test-Path -LiteralPath $tmpOut) { (Get-Content -LiteralPath $tmpOut -Raw -Encoding UTF8).Trim() } else { '' }
        if ($outText) { Write-Output $outText }
        if ($proc.ExitCode -ne 0) { exit $proc.ExitCode }
        exit 0
    } catch {
        Write-Output "FAIL:需要 Windows 管理员授权才能操作防火墙或系统设置（用户已取消或拒绝 UAC）。"
        exit 1
    } finally {
        Remove-Item -LiteralPath $wrapper,$tmpOut -Force -ErrorAction SilentlyContinue
    }
}

function Get-ClaudeFamilyProcesses {
    $desktopPids = @()
    $cliPids = @()
    try {
        $desktopPids = @(Get-Process -Name 'Claude' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Id)
    } catch {}
    try {
        $cliNative = @(Get-Process -Name 'claude' -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -ceq 'claude' -or $_.Path -match 'claude\.exe$' } | Select-Object -ExpandProperty Id)
        $cliPids += $cliNative
    } catch {}
    try {
        $procs = Get-CimInstance Win32_Process -Filter "Name='node.exe' OR Name='bun.exe' OR Name='deno.exe' OR Name='claude.exe'" -ErrorAction SilentlyContinue
        foreach ($pr in $procs) {
            $cmd = [string]$pr.CommandLine
            $name = [string]$pr.Name
            if ($name -ieq 'claude.exe' -or $cmd -match '@anthropic-ai[\\/]+claude-code|claude-code[\\/]+cli|node_modules[\\/]+@anthropic-ai|bin[\\/]+claude(\.js|\.cmd)?\b') {
                if ($cliPids -notcontains [int]$pr.ProcessId) {
                    $cliPids += [int]$pr.ProcessId
                }
            }
        }
    } catch {}
    # Deduplicate overlapping case-insensitive Windows names (Claude.exe desktop vs claude.exe CLI)
    $desktopSet = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($id in $desktopPids) {
        try {
            $p = Get-Process -Id $id -ErrorAction SilentlyContinue
            if ($p -and $p.Path -and $p.Path -match '(?i)AnthropicClaude|WindowsApps.*Claude|Programs\\Claude\\Claude\.exe') {
                [void]$desktopSet.Add([int]$id)
            } elseif ($p -and $p.ProcessName -ceq 'Claude') {
                [void]$desktopSet.Add([int]$id)
            }
        } catch {}
    }
    $cleanCli = @($cliPids | Where-Object { -not $desktopSet.Contains([int]$_) } | Select-Object -Unique)
    $cleanDesktop = @($desktopSet)
    return [pscustomobject]@{
        desktopPids = $cleanDesktop
        cliPids     = $cleanCli
    }
}

function Stop-ClaudeFamilyProcesses {
    for ($round = 0; $round -lt 3; $round++) {
        $found = Get-ClaudeFamilyProcesses
        $all = @($found.desktopPids) + @($found.cliPids)
        if ($all.Count -eq 0) { break }
        foreach ($pidItem in $all) {
            try { Stop-Process -Id $pidItem -Force -ErrorAction SilentlyContinue } catch {}
        }
        Start-Sleep -Milliseconds 300
    }
    return (Get-ClaudeFamilyProcesses)
}

function Find-ClaudeExecutables {
    $paths = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'AnthropicClaude\Claude.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Claude\Claude.exe'),
        (Join-Path $env:USERPROFILE '.local\bin\claude.exe'),
        (Join-Path $env:USERPROFILE '.claude\local\claude.exe')
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { [void]$paths.Add((Resolve-Path -LiteralPath $c).Path) }
    }
    # Check versioned AnthropicClaude app-* folders
    $acDir = Join-Path $env:LOCALAPPDATA 'AnthropicClaude'
    if (Test-Path -LiteralPath $acDir) {
        Get-ChildItem -Path $acDir -Filter 'Claude.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue | ForEach-Object { [void]$paths.Add($_.FullName) }
    }
    # Check PATH for native claude.exe
    try {
        $cmd = Get-Command claude.exe -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd -and $cmd.Source -and (Test-Path -LiteralPath $cmd.Source -PathType Leaf)) {
            [void]$paths.Add($cmd.Source)
        }
    } catch {}
    return @($paths)
}

function Set-HostsLock([bool]$Enable) {
    $raw = if (Test-Path -LiteralPath $HOSTS_FILE) { Get-Content -LiteralPath $HOSTS_FILE -Raw -Encoding UTF8 -ErrorAction SilentlyContinue } else { '' }
    if ($null -eq $raw) { $raw = '' }
    $pattern = "(?ms)\r?\n?$([Regex]::Escape($HOSTS_BEGIN)).*?$([Regex]::Escape($HOSTS_END))\r?\n?"
    $cleaned = [Regex]::Replace($raw, $pattern, "`r`n").TrimEnd()
    if ($Enable) {
        $blockLines = @($HOSTS_BEGIN)
        foreach ($d in $BLOCKED_DOMAINS) {
            $blockLines += "0.0.0.0 $d"
            $blockLines += ":: $d"
        }
        $blockLines += $HOSTS_END
        $newContent = $cleaned + "`r`n`r`n" + ($blockLines -join "`r`n") + "`r`n"
    } else {
        $newContent = $cleaned + "`r`n"
    }
    [IO.File]::WriteAllText($HOSTS_FILE, $newContent, (New-Object Text.UTF8Encoding($false)))
    try { Clear-DnsClientCache -ErrorAction SilentlyContinue } catch {}
}

function Test-HostsLocked {
    if (-not (Test-Path -LiteralPath $HOSTS_FILE)) { return $false }
    try {
        $raw = Get-Content -LiteralPath $HOSTS_FILE -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
        return ($raw -and $raw.Contains($HOSTS_BEGIN))
    } catch { return $false }
}

function Test-FirewallLocked {
    try {
        $rules = @(Get-NetFirewallRule -Group $FW_GROUP -ErrorAction SilentlyContinue)
        return ($rules.Count -gt 0)
    } catch { return $false }
}

function Enable-FirewallLock {
    # Remove any stale group rules first for idempotency
    try { Remove-NetFirewallRule -Group $FW_GROUP -ErrorAction SilentlyContinue } catch {}
    $exes = Find-ClaudeExecutables
    $idx = 0
    foreach ($exe in $exes) {
        $idx++
        New-NetFirewallRule -DisplayName "WANHE Claude Guard Lockdown #$idx" `
            -Group $FW_GROUP -Direction Outbound -Action Block -Program $exe -Profile Any -Enabled True | Out-Null
    }
    # Always ensure at least a sentinel rule exists even before Claude.exe is installed
    if ($idx -eq 0) {
        New-NetFirewallRule -DisplayName "WANHE Claude Guard Lockdown Sentinel" `
            -Group $FW_GROUP -Direction Outbound -Action Block -RemoteAddress '160.79.104.0/23' -Profile Any -Enabled True | Out-Null
    }
    Set-HostsLock $true
    [IO.File]::WriteAllText($LOCK_STATE_FILE, 'LOCKED', (New-Object Text.UTF8Encoding($false)))
    Write-GuardLog "LOCKDOWN_ARMED rules=$idx hosts=blocked"
}

function Disable-FirewallLock {
    try { Remove-NetFirewallRule -Group $FW_GROUP -ErrorAction SilentlyContinue } catch {}
    Set-HostsLock $false
    [IO.File]::WriteAllText($LOCK_STATE_FILE, 'UNLOCKED', (New-Object Text.UTF8Encoding($false)))
    Write-GuardLog "LOCKDOWN_RELEASED"
}

function Save-SystemBaseline {
    if (Test-Path -LiteralPath $BASELINE_FILE) {
        return (Get-Content -LiteralPath $BASELINE_FILE -Raw -Encoding UTF8 | ConvertFrom-Json)
    }
    $tz = Get-TimeZone
    $culture = (Get-Culture).Name
    $ipv6 = @(Get-NetAdapterBinding -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue | Where-Object { $_.Enabled } | Select-Object -ExpandProperty Name)
    $obj = [pscustomobject]@{
        timeZoneId      = $tz.Id
        timeZoneDisplay = $tz.StandardName
        culture         = $culture
        ipv6Adapters    = @($ipv6)
        capturedAt      = (Get-Date).ToString('o')
    }
    [IO.File]::WriteAllText($BASELINE_FILE, ($obj | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
    Write-GuardLog "BASELINE_SAVED tz=$($tz.Id) culture=$culture ipv6=$($ipv6.Count)"
    return $obj
}

function Format-BaselineSummary {
    if (-not (Test-Path -LiteralPath $BASELINE_FILE)) {
        return '尚未捕获（首次修复前将自动备份）'
    }
    try {
        $b = Get-Content -LiteralPath $BASELINE_FILE -Raw -Encoding UTF8 | ConvertFrom-Json
        $tzName = if ($b.timeZoneId -eq 'China Standard Time') { '中国标准时间' } else { [string]$b.timeZoneId }
        $cnt = @($b.ipv6Adapters).Count
        return "$tzName · $($b.culture) · IPv6($cnt)"
    } catch {
        return '基线文件读取异常'
    }
}

switch ($Command) {
    'backup-baseline' {
        $b = Save-SystemBaseline
        Write-Output ("OK:baseline=" + (Format-BaselineSummary))
    }
    'status-json' {
        $procs = Get-ClaudeFamilyProcesses
        $fw = Test-FirewallLocked
        $hl = Test-HostsLocked
        $fileState = if (Test-Path -LiteralPath $LOCK_STATE_FILE) { (Get-Content -LiteralPath $LOCK_STATE_FILE -Raw -Encoding UTF8).Trim() } else { '' }
        $locked = ($fw -or $hl -or ($fileState -eq 'LOCKED'))
        $obj = [pscustomobject]@{
            locked         = $locked
            firewallActive = $fw
            hostsLocked    = $hl
            desktopCount   = @($procs.desktopPids).Count
            cliCount       = @($procs.cliPids).Count
            hasBaseline    = (Test-Path -LiteralPath $BASELINE_FILE)
            baselineText   = (Format-BaselineSummary)
        }
        Write-Output ($obj | ConvertTo-Json -Compress)
    }
    'lock' {
        if (-not (Test-IsAdmin)) { Invoke-SelfElevated 'lock' }
        Enable-FirewallLock
        $rem = Stop-ClaudeFamilyProcesses
        Write-Output "OK:已启用防火墙硬锁死与域名熔断，已清零 Claude 桌面版及 CLI 进程（剩余桌面=$(@($rem.desktopPids).Count), CLI=$(@($rem.cliPids).Count)）。"
    }
    'unlock' {
        # Strict Gate: run 18-probe audit BEFORE requesting elevation or unlocking!
        if (-not $Elevated) {
            if (-not (Test-Path -LiteralPath $CORE -PathType Leaf)) {
                Write-Output "FAIL:未找到核心安检脚本，拒绝解锁。"
                exit 1
            }
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $CORE checkdetail *> $null
            if ($LASTEXITCODE -ne 0) {
                Write-Output "FAIL:18 项环境安检存在未通过的硬性项！已拒绝解锁，继续维持防火墙硬锁死。"
                exit 1
            }
            if (-not (Test-IsAdmin)) { Invoke-SelfElevated 'unlock' }
        }
        Disable-FirewallLock
        Write-Output "OK:18 项硬性安检已通过，防火墙与域名锁已原子解除，2 秒守卫持续在线。"
    }
    'restore-system' {
        if (-not (Test-IsAdmin)) { Invoke-SelfElevated 'restore-system' }
        # STEP 1: Hard-lock firewall + hosts FIRST so zero packets can ever leak during OS revert!
        Enable-FirewallLock
        # STEP 2: Kill ALL Claude Desktop & Claude Code CLI processes and verify 0 remaining!
        $rem = Stop-ClaudeFamilyProcesses
        if ((@($rem.desktopPids).Count + @($rem.cliPids).Count) -gt 0) {
            Write-Output "FAIL:检测到仍有未退出的 Claude/CLI 进程，已中止还原系统并保持防火墙硬锁死。"
            exit 1
        }
        # STEP 3: Restore original OS baseline safely
        $tzTarget = 'China Standard Time'
        $cultureTarget = 'zh-CN'
        $ipv6List = @()
        if (Test-Path -LiteralPath $BASELINE_FILE) {
            try {
                $b = Get-Content -LiteralPath $BASELINE_FILE -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($b.timeZoneId) { $tzTarget = [string]$b.timeZoneId }
                if ($b.culture) { $cultureTarget = [string]$b.culture }
                if ($b.ipv6Adapters) { $ipv6List = @($b.ipv6Adapters) }
            } catch {}
        }
        try { Set-TimeZone -Id $tzTarget -ErrorAction Stop } catch { Write-GuardLog "WARN_TZ:$($_.Exception.Message)" }
        try { Set-Culture -CultureInfo $cultureTarget -ErrorAction SilentlyContinue } catch {}
        if ($ipv6List.Count -gt 0) {
            foreach ($nicName in $ipv6List) {
                try { Enable-NetAdapterBinding -Name $nicName -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue } catch {}
            }
        } else {
            # Fallback: re-enable IPv6 on up physical adapters if no baseline list was captured
            Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' } | ForEach-Object {
                try { Enable-NetAdapterBinding -Name $_.Name -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue } catch {}
            }
        }
        try { Clear-DnsClientCache -ErrorAction SilentlyContinue } catch {}
        Write-GuardLog "SAFE_RESTORE_DONE tz=$tzTarget culture=$cultureTarget locked=true"
        # STEP 4: Stay LOCKED!
        Write-Output "OK:安全还原完成！已先锁死防火墙并清零 Desktop/CLI 进程，再还原时区($tzTarget)、地区($cultureTarget)与原始 IPv6；Claude/CLI 继续保持断网锁死防误触。"
    }
    default {
        Write-Output "FAIL:未知命令 $Command"
        exit 1
    }
}
