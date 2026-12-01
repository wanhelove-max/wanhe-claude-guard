# SPDX-License-Identifier: AGPL-3.0-only
# Modified by WANHE AI on 2026-12-01 — WANHE Claude Guard v2.0.0
# Kernel Firewall Lockdown (Desktop Classic/MSIX + Claude Code CLI) & Verified 4-Step Safe OS Restore
param(
    [Parameter(Position = 0)]
    [ValidateSet('status-json', 'backup-baseline', 'lock', 'unlock', 'restore-system')]
    [string]$Command = 'status-json',
    [string]$TargetProfile = '',
    [string]$TargetSid = '',
    [string]$CoreScriptPath = '',
    [ValidateSet('', 'zh-CN')]
    [string]$FallbackPreset = '',
    [switch]$Elevated
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

function Resolve-ValidatedProfile([string]$Candidate) {
    if ([string]::IsNullOrWhiteSpace($Candidate)) {
        return $env:USERPROFILE
    }
    $full = [IO.Path]::GetFullPath($Candidate.Trim())
    if (-not (Test-Path -LiteralPath $full -PathType Container)) {
        throw "无效的用户目录：$full"
    }
    $switcherDir = Join-Path $full '.claude-switcher'
    if ($full -ine $env:USERPROFILE -and -not (Test-Path -LiteralPath $switcherDir -PathType Container)) {
        throw "目标用户目录未初始化 .claude-switcher：$full"
    }
    return $full
}

$PROFILE_ROOT = Resolve-ValidatedProfile $TargetProfile
$CALLER_SID = if (-not [string]::IsNullOrWhiteSpace($TargetSid)) {
    $TargetSid.Trim()
} else {
    [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
}
$CURRENT_SID = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value

$BASE = Join-Path $PROFILE_ROOT '.claude-switcher'

$BASELINE_FILE = Join-Path $BASE 'system-baseline.json'
$LOCK_STATE_FILE = Join-Path $BASE 'lockdown.state'
$LOG_FILE = Join-Path $BASE 'lockdown.log'

$MACHINE_DIR = Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'WANHE-ClaudeGuard'
$MACHINE_STATE_FILE = Join-Path $MACHINE_DIR 'lockdown.json'
$HOSTS_BACKUP_FILE = Join-Path $MACHINE_DIR 'hosts.wanhe-bak'

$FW_GROUP = 'WANHE-ClaudeGuard-Lockdown'
$FW_DOMAIN_IP_NAME = 'WANHE Claude Guard Lockdown DomainIP'
$HOSTS_FILE = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$HOSTS_BEGIN = '# WANHE-CLAUDE-GUARD-LOCK:BEGIN'
$HOSTS_END   = '# WANHE-CLAUDE-GUARD-LOCK:END'
$BLOCKED_DOMAINS = @(
    'claude.ai', 'www.claude.ai', 'api.anthropic.com', 'console.anthropic.com',
    'statsig.anthropic.com', 'a-api.anthropic.com', 'servd-anthropic-website.b-cdn.net'
)

function Assert-ProtectedCorePath([string]$Expected, [string]$Actual) {
    if (-not [string]::Equals($Actual,$Expected,[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Run machine operations via WANHE-ClaudeGuard.exe.'
    }
    foreach ($path in @((Split-Path (Split-Path $Expected)),(Split-Path $Expected),$Expected)) {
        $item = Get-Item -LiteralPath $path -Force -ErrorAction Stop
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected reparse point.' }
        $acl = Get-Acl -LiteralPath $path -ErrorAction Stop
        $owner = $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value
        if ($owner -notin @('S-1-5-32-544','S-1-5-18')) { throw 'Unexpected privileged path owner.' }
        foreach ($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
            if ($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin @('S-1-5-32-544','S-1-5-18') -and
                ([int]$rule.FileSystemRights -band (-bnot [int]([Security.AccessControl.FileSystemRights]'ReadAndExecute, Synchronize')))) {
                throw 'Writable privileged script or ancestor.'
            }
        }
    }
}

$protectedCore = Join-Path $MACHINE_DIR 'bin\claude-switch.ps1'
$CORE = if ($CoreScriptPath) { $CoreScriptPath } else { $protectedCore }
$machineOp = $Command -in @('lock','unlock','restore-system')
if ($machineOp -and ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $env:PSModulePath = Join-Path $PSHOME 'Modules'
    Assert-ProtectedCorePath (Join-Path $MACHINE_DIR 'bin\wanhe-lockdown.ps1') $PSCommandPath
    Assert-ProtectedCorePath $protectedCore $CORE
    $LOG_FILE = Join-Path $MACHINE_DIR 'lockdown.log'
}

function Emit-Line([string]$Line) { Write-Output $Line }

function Write-GuardLog([string]$Msg) {
    try {
        "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [sid=$CALLER_SID] $Msg" | Out-File -Append -Encoding utf8 $LOG_FILE
    } catch {}
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Save-FileAtomic([string]$Path, [string]$Content) {
    $dir = Split-Path -Parent $Path
    if ($dir) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $tmp = "$Path." + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::WriteAllText($tmp, $Content, (New-Object Text.UTF8Encoding($false)))
        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            [IO.File]::Replace($tmp, $Path, [NullString]::Value, $true)
        } else {
            Move-Item -LiteralPath $tmp -Destination $Path -Force -ErrorAction Stop
        }
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    }
}

function Invoke-WithKernelMutex([scriptblock]$Action) {
    $mutex = $null
    $acquired = $false
    try {
        $mutex = New-Object System.Threading.Mutex($false, 'Global\WANHEClaudeGuard.KernelTx')
        try {
            $acquired = $mutex.WaitOne(15000)
        } catch [System.Threading.AbandonedMutexException] {
            $acquired = $true
        }
        if (-not $acquired) {
            throw '另一个防火墙/系统还原事务正在执行中，请稍候重试。'
        }
        if ([IO.File]::Exists($MACHINE_STATE_FILE)) {
            $owner = [IO.File]::ReadAllText($MACHINE_STATE_FILE) | ConvertFrom-Json -ErrorAction Stop
            if ($owner.state -ne 'UNLOCKED' -and $owner.ownerSid -ne $CALLER_SID) {
                throw 'Another Windows user owns the machine lock.'
            }
        }
        & $Action
    } finally {
        if ($acquired -and $mutex) {
            try { $mutex.ReleaseMutex() } catch {}
        }
        if ($mutex) { $mutex.Dispose() }
    }
}

function Invoke-SelfElevated([string]$Cmd, [string]$Preset = '') {
    Emit-Line 'FAIL:Use WANHE-ClaudeGuard.exe for UAC. Script self-elevation is disabled.'
    $script:elevatedCode = 1
}

function Get-ClaudeFamilyProcesses {
    $desktopSet = New-Object 'System.Collections.Generic.HashSet[int]'
    $cliSet = New-Object 'System.Collections.Generic.HashSet[int]'

    # Query Win32_Process once for exact executable path + command line (prevents broad false positives).
    $allProcs = @(Get-CimInstance Win32_Process -Filter "Name='Claude.exe' OR Name='claude.exe' OR Name='node.exe' OR Name='bun.exe' OR Name='deno.exe'" -ErrorAction Stop)

    foreach ($pr in $allProcs) {
        if ([int]$pr.SessionId -ne [Diagnostics.Process]::GetCurrentProcess().SessionId) { continue }
        $procId = [int]$pr.ProcessId
        $nm = [string]$pr.Name
        $exe = [string]$pr.ExecutablePath
        $cmd = [string]$pr.CommandLine

        if ($nm -ieq 'claude.exe') {
            if ($exe -match '(?i)AnthropicClaude|WindowsApps.*Claude|\\Programs\\Claude\\Claude\.exe') {
                [void]$desktopSet.Add($procId)
            } elseif ($exe -match '(?i)\\\.local\\bin\\claude\.exe|\\\.claude\\|claude-code|npm|volta|fnm|scoop|winget') {
                [void]$cliSet.Add($procId)
            } elseif ($nm -ceq 'Claude.exe') {
                [void]$desktopSet.Add($procId)
            } else {
                [void]$cliSet.Add($procId)
            }
        } else {
            # Surgical Claude Code CLI match ONLY — never kill unrelated Node apps using @anthropic-ai/sdk!
            if ($cmd -match '(?i)^\s*(?:"[^"]+"|\S+)\s+(?:"[^"]*[\\/]@anthropic-ai[\\/]claude-code[\\/]cli\.m?js"|[^\s"]*[\\/]@anthropic-ai[\\/]claude-code[\\/]cli\.m?js)(?:\s|$)') {
                [void]$cliSet.Add($procId)
            }
        }
    }

    # Fallback via Get-Process in case WMI/CIM lacks ExecutablePath for protected/MSIX Desktop process
    try {
        foreach ($gp in @(Get-Process -Name 'Claude' -ErrorAction SilentlyContinue)) {
            if ($gp.SessionId -ne [Diagnostics.Process]::GetCurrentProcess().SessionId) { continue }
            $id = [int]$gp.Id
            if (-not $cliSet.Contains($id)) {
                $pPath = ''
                try { $pPath = [string]$gp.Path } catch {}
                if ($pPath -and $pPath -match '(?i)\\\.local\\bin\\claude\.exe|\\\.claude\\|claude-code') {
                    [void]$cliSet.Add($id)
                } else {
                    [void]$desktopSet.Add($id)
                }
            }
        }
    } catch {}

    $cleanCli = @($cliSet | Where-Object { -not $desktopSet.Contains($_) })
    return [pscustomobject]@{
        desktopPids = @($desktopSet)
        cliPids     = $cleanCli
    }
}

function Stop-ClaudeFamilyProcesses {
    for ($round = 0; $round -lt 5; $round++) {
        $found = Get-ClaudeFamilyProcesses
        $all = @($found.desktopPids) + @($found.cliPids)
        if ($all.Count -eq 0) { break }
        foreach ($pidItem in $all) {
            try { Stop-Process -Id $pidItem -Force -ErrorAction SilentlyContinue } catch {}
        }
        Start-Sleep -Milliseconds 350
    }
    return (Get-ClaudeFamilyProcesses)
}

function Get-ClaudeTargetInventory {
    $desktopPaths = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $cliNativePaths = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $cliNodeDetected = $false

    $localApp = Join-Path $PROFILE_ROOT 'AppData\Local'
    $roamingApp = Join-Path $PROFILE_ROOT 'AppData\Roaming'

    # 1. Classic Electron / Squirrel Desktop paths under caller profile + Program Files
    $desktopCandidates = @(
        (Join-Path $localApp 'AnthropicClaude\Claude.exe'),
        (Join-Path $localApp 'Programs\Claude\Claude.exe'),
        (Join-Path $env:ProgramFiles 'Claude\Claude.exe')
    )
    foreach ($c in $desktopCandidates) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) {
            try { [void]$desktopPaths.Add((Resolve-Path -LiteralPath $c).Path) } catch {}
        }
    }
    $acDir = Join-Path $localApp 'AnthropicClaude'
    if (Test-Path -LiteralPath $acDir -PathType Container) {
        Get-ChildItem -LiteralPath $acDir -Filter 'Claude.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue |
            ForEach-Object { [void]$desktopPaths.Add($_.FullName) }
    }

    # 2. Windows Store / MSIX Claude Desktop package discovery (current user + AllUsers when elevated)
    $msixPkgs = @()
    try { $msixPkgs += @(Get-AppxPackage -Name '*Claude*' -ErrorAction SilentlyContinue) } catch {}
    if (Test-IsAdmin) {
        try { $msixPkgs += @(Get-AppxPackage -AllUsers -Name '*Claude*' -ErrorAction SilentlyContinue) } catch {}
    }
    foreach ($pkg in $msixPkgs) {
        if ($pkg -and $pkg.InstallLocation -and (Test-Path -LiteralPath $pkg.InstallLocation -PathType Container)) {
            Get-ChildItem -LiteralPath $pkg.InstallLocation -Filter 'Claude.exe' -Recurse -Depth 3 -ErrorAction SilentlyContinue |
                ForEach-Object { [void]$desktopPaths.Add($_.FullName) }
        }
    }

    # 3. Native Claude Code CLI executables
    $cliCandidates = @(
        (Join-Path $PROFILE_ROOT '.local\bin\claude.exe'),
        (Join-Path $PROFILE_ROOT '.claude\local\claude.exe')
    )
    foreach ($c in $cliCandidates) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) {
            try { [void]$cliNativePaths.Add((Resolve-Path -LiteralPath $c).Path) } catch {}
        }
    }
    try {
        foreach ($cmd in @(Get-Command claude.exe -All -ErrorAction SilentlyContinue)) {
            if ($cmd -and $cmd.Source -and (Test-Path -LiteralPath $cmd.Source -PathType Leaf)) {
                $src = (Resolve-Path -LiteralPath $cmd.Source).Path
                if (-not $desktopPaths.Contains($src)) { [void]$cliNativePaths.Add($src) }
            }
        }
    } catch {}

    # 4. Node / Bun / Deno hosted @anthropic-ai/claude-code detection
    $nodeCliMarkers = @(
        (Join-Path $roamingApp 'npm\node_modules\@anthropic-ai\claude-code'),
        (Join-Path $roamingApp 'npm\claude.cmd'),
        (Join-Path $PROFILE_ROOT '.bun\install\global\node_modules\@anthropic-ai\claude-code'),
        (Join-Path $PROFILE_ROOT '.volta\tools\image\packages\@anthropic-ai\claude-code')
    )
    foreach ($m in $nodeCliMarkers) {
        if (Test-Path -LiteralPath $m) { $cliNodeDetected = $true; break }
    }

    return [pscustomobject]@{
        desktopPaths    = @($desktopPaths)
        cliNativePaths  = @($cliNativePaths)
        cliNodeDetected = $cliNodeDetected
    }
}

function Set-HostsLock([bool]$Enable) {
    if (-not (Test-Path -LiteralPath $HOSTS_FILE -PathType Leaf)) {
        throw "系统 hosts 文件不存在：$HOSTS_FILE"
    }
    # CRITICAL: Never swallow a read failure into an empty string (would wipe user hosts entries!).
    $raw = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($HOSTS_FILE))

    if (-not [IO.File]::Exists($HOSTS_BACKUP_FILE)) { [IO.File]::Copy($HOSTS_FILE,$HOSTS_BACKUP_FILE,$false) }
    # Latin-1 maps bytes one-to-one, including a BOM. Own the separator preceding our block.
    $pattern = "(?ms)\r\n$([Regex]::Escape($HOSTS_BEGIN))\r?\n.*?^$([Regex]::Escape($HOSTS_END))\r?$\n?"
    $cleaned = [Regex]::Replace($raw,$pattern,'')
    if ($cleaned.Contains($HOSTS_BEGIN) -or $cleaned.Contains($HOSTS_END)) { throw 'Unrecognized hosts block. Original retained.' }
    if ($Enable) {
        $blockLines = @($HOSTS_BEGIN)
        foreach ($d in $BLOCKED_DOMAINS) {
            $blockLines += "0.0.0.0 $d"
            $blockLines += ":: $d"
        }
        $blockLines += $HOSTS_END
        $newContent = $cleaned + "`r`n" + ($blockLines -join "`r`n") + "`r`n"
    } else {
        $newContent = $cleaned
    }

    # Verify original content did not change concurrently before writing
    $recheck = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($HOSTS_FILE))
    if ($recheck -cne $raw) {
        throw '系统 hosts 文件在读写间隙发生并发变更，已中止写入以保护原有记录。'
    }

    $tmpHosts = Join-Path (Split-Path -Parent $HOSTS_FILE) ('hosts.wanhe-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllBytes($tmpHosts,[Text.Encoding]::GetEncoding(28591).GetBytes($newContent))
        [IO.File]::Replace($tmpHosts, $HOSTS_FILE, [NullString]::Value, $true)
    } finally {
        if (Test-Path -LiteralPath $tmpHosts) { Remove-Item -LiteralPath $tmpHosts -Force -ErrorAction SilentlyContinue }
    }

    # Read-back verification
    $after = [IO.File]::ReadAllText($HOSTS_FILE, [Text.Encoding]::UTF8)
    if ($Enable) {
        if (-not $after.Contains($HOSTS_BEGIN) -or -not $after.Contains($HOSTS_END)) {
            throw 'hosts 锁死标记回读验证失败。'
        }
        foreach ($d in $BLOCKED_DOMAINS) {
            if ($after -notmatch "(?m)^0\.0\.0\.0\s+$([Regex]::Escape($d))\s*$") {
                throw "hosts 域名拦截回读验证失败：$d"
            }
        }
    } else {
        if ($after.Contains($HOSTS_BEGIN) -or $after.Contains($HOSTS_END)) {
            throw 'hosts 锁死标记清除后仍存在残留。'
        }
    }
    try { Clear-DnsClientCache -ErrorAction SilentlyContinue } catch {}
}

function Test-HostsLockComplete {
    if (-not (Test-Path -LiteralPath $HOSTS_FILE -PathType Leaf)) {
        return [pscustomobject]@{ complete = $false; anyMarker = $false; readable = $false }
    }
    try {
        $raw = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($HOSTS_FILE))
    } catch {
        return [pscustomobject]@{ complete = $false; anyMarker = $false; readable = $false }
    }
    $hasBegin = $raw.Contains($HOSTS_BEGIN)
    $hasEnd = $raw.Contains($HOSTS_END)
    if (-not $hasBegin -and -not $hasEnd) {
        return [pscustomobject]@{ complete = $false; anyMarker = $false; readable = $true }
    }
    if (-not ($hasBegin -and $hasEnd)) {
        return [pscustomobject]@{ complete = $false; anyMarker = $true; readable = $true }
    }
    $m = [Regex]::Match($raw, "(?ms)$([Regex]::Escape($HOSTS_BEGIN))(.*?)$([Regex]::Escape($HOSTS_END))")
    if (-not $m.Success) {
        return [pscustomobject]@{ complete = $false; anyMarker = $true; readable = $true }
    }
    $section = $m.Groups[1].Value
    $allPresent = $true
    foreach ($d in $BLOCKED_DOMAINS) {
        if ($section -notmatch "(?m)^0\.0\.0\.0[ \t]+$([Regex]::Escape($d))[ \t]*\r?$" -or $section -notmatch "(?m)^::[ \t]+$([Regex]::Escape($d))[ \t]*\r?$") {
            $allPresent = $false
            break
        }
    }
    return [pscustomobject]@{ complete = $allPresent; anyMarker = $true; readable = $true }
}

function Get-FirewallStatus {
    $profilesEnabled = $false
    $profileNames = @()
    $disabledProfiles = @()
    try {
        $profs = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)
        $enabledProfs = @($profs | Where-Object { $_.Enabled -eq $true })
        $disabledProfiles = @('Domain','Private','Public' | Where-Object { $_ -notin @($enabledProfs.Name) })
        $profilesEnabled = ($disabledProfiles.Count -eq 0)
        $profileNames = @($enabledProfs | Select-Object -ExpandProperty Name)
    } catch {
        $profilesEnabled = $false
        $disabledProfiles = @('Domain','Private','Public')
    }

    $rules = @()
    try {
        $rules = @(Get-NetFirewallRule -PolicyStore ActiveStore -ErrorAction Stop | Where-Object Group -eq $FW_GROUP)
    } catch { throw '读取有效防火墙策略失败' }

    $effectiveRules = @($rules | Where-Object {
        $_.Profile -eq 'Any' -and $_.Enabled -eq 'True' -and $_.Direction -eq 'Outbound' -and $_.Action -eq 'Block'
    })
    $coveredPrograms = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $hasDomainIpRule = $false
    foreach ($r in $effectiveRules) {
        $port = Get-NetFirewallPortFilter -AssociatedNetFirewallRule $r -ErrorAction Stop
        $addr = Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $r -ErrorAction Stop
        $svc = Get-NetFirewallServiceFilter -AssociatedNetFirewallRule $r -ErrorAction Stop
        $iface = Get-NetFirewallInterfaceFilter -AssociatedNetFirewallRule $r -ErrorAction Stop
        $itype = Get-NetFirewallInterfaceTypeFilter -AssociatedNetFirewallRule $r -ErrorAction Stop
        if ([string]$port.Protocol -ne 'Any' -or [string]$port.LocalPort -ne 'Any' -or [string]$port.RemotePort -ne 'Any' -or
            [string]$addr.LocalAddress -ne 'Any' -or [string]$svc.Service -ne 'Any' -or [string]$iface.InterfaceAlias -ne 'Any' -or
            [string]$itype.InterfaceType -ne 'Any') { continue }
        if ($r.DisplayName -ne $FW_DOMAIN_IP_NAME -and [string]$addr.RemoteAddress -ne 'Any') { continue }
        if ($r.DisplayName -eq $FW_DOMAIN_IP_NAME) {
            $address = Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $r -ErrorAction Stop
            if (@($address.RemoteAddress) -contains '160.79.104.0/23' -or @($address.RemoteAddress) -contains '160.79.104.0/255.255.254.0') { $hasDomainIpRule = $true }
            continue
        }
        try {
            $af = Get-NetFirewallApplicationFilter -AssociatedNetFirewallRule $r -ErrorAction SilentlyContinue
            if ($af -and $af.Program -and $af.Program -ne 'Any') {
                $expanded = [Environment]::ExpandEnvironmentVariables([string]$af.Program)
                [void]$coveredPrograms.Add($expanded)
            }
        } catch {}
    }

    return [pscustomobject]@{
        profilesEnabled  = $profilesEnabled
        enabledProfiles  = $profileNames
        disabledProfiles = $disabledProfiles
        totalRules       = $rules.Count
        effectiveRules   = $effectiveRules.Count
        hasDomainIpRule  = $hasDomainIpRule
        coveredPrograms  = @($coveredPrograms)
    }
}

function Write-MachineAndUserLockState([string]$State, [string]$Reason = '') {
    $payload = [ordered]@{
        state      = $State
        updatedAt  = (Get-Date).ToString('o')
        ownerSid   = $CALLER_SID
        reason     = $Reason
    }
    $json = [pscustomobject]$payload | ConvertTo-Json -Compress
    Save-FileAtomic $MACHINE_STATE_FILE $json
    # Machine state is authoritative. Never write through a caller-owned directory.
}

function Read-RecordedLockState {
    if (Test-Path -LiteralPath $MACHINE_STATE_FILE -PathType Leaf) {
        try {
            $obj = [IO.File]::ReadAllText($MACHINE_STATE_FILE, [Text.Encoding]::UTF8) | ConvertFrom-Json -ErrorAction Stop
            if ($obj.state -in @('LOCKED','UNLOCKED')) { return [string]$obj.state }; return 'PARTIAL'
        } catch { return 'PARTIAL' }
    }
    if (Test-Path -LiteralPath $LOCK_STATE_FILE -PathType Leaf) {
        try { return ([IO.File]::ReadAllText($LOCK_STATE_FILE, [Text.Encoding]::UTF8)).Trim() } catch {}
    }
    return 'UNLOCKED'
}

function Get-LockEvaluation {
    $inv = Get-ClaudeTargetInventory
    $fw = Get-FirewallStatus
    $hl = Test-HostsLockComplete
    $rec = Read-RecordedLockState
    $procs = Get-ClaudeFamilyProcesses

    $coveredSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($p in $fw.coveredPrograms) { [void]$coveredSet.Add($p) }

    $uncoveredDesktop = @($inv.desktopPaths | Where-Object { -not $coveredSet.Contains($_) })
    $uncoveredCliNative = @($inv.cliNativePaths | Where-Object { -not $coveredSet.Contains($_) })

    $desktopCovered = ($inv.desktopPaths.Count -eq 0) -or ($uncoveredDesktop.Count -eq 0)
    $cliNativeCovered = ($inv.cliNativePaths.Count -eq 0) -or ($uncoveredCliNative.Count -eq 0)

    $anyLockSignal = ($fw.totalRules -gt 0) -or $hl.anyMarker -or ($rec -ne 'UNLOCKED') -or -not $hl.readable
    $degraded = @()
    if ($anyLockSignal) {
        if (@($procs.desktopPids).Count + @($procs.cliPids).Count -gt 0) { $degraded += 'Claude processes still running' }
        if ($inv.cliNodeDetected) { $degraded += 'Node/Bun/Deno CLI lacks a program-specific firewall rule' }
        if ($inv.desktopPaths.Count + $inv.cliNativePaths.Count -eq 0) { $degraded += 'No verified native target' }
        if (-not $fw.profilesEnabled) {
            $offList = if ($fw.disabledProfiles -and $fw.disabledProfiles.Count -gt 0) { $fw.disabledProfiles -join '/' } else { 'ActiveStore' }
            $degraded += "Windows 防火墙配置未开启（$offList），出站阻断规则无法生效"
        }
        if ($fw.effectiveRules -eq 0) { $degraded += '缺少有效的防火墙出站阻断规则' }
        if (-not $fw.hasDomainIpRule) { $degraded += '缺少 Anthropic 域 IP 兜底阻断规则' }
        if (-not $hl.complete) { $degraded += 'hosts 域名熔断条目不完整或不可读' }
        if (-not $desktopCovered) { $degraded += "存在未纳入防火墙规则的 Claude 桌面版路径($($uncoveredDesktop.Count))" }
        if (-not $cliNativeCovered) { $degraded += "存在未纳入防火墙规则的本地 claude.exe($($uncoveredCliNative.Count))" }
    }

    $lockStatus = 'UNLOCKED'
    if ($anyLockSignal) {
        if ($degraded.Count -eq 0 -and $fw.profilesEnabled -and $fw.effectiveRules -gt 0 -and $hl.complete -and $rec -eq 'LOCKED') {
            $lockStatus = 'LOCKED'
        } else {
            $lockStatus = 'PARTIAL'
        }
    }

    $cliCoverageMode = if ($inv.cliNativePaths.Count -gt 0 -and $inv.cliNodeDetected) {
        'native-fw+domain-ip+hosts+guard'
    } elseif ($inv.cliNativePaths.Count -gt 0) {
        'native-fw+domain-ip+hosts+guard'
    } elseif ($inv.cliNodeDetected) {
        'node-cli(domain-ip+hosts+guard)'
    } else {
        'domain-ip+hosts+guard'
    }

    return [pscustomobject]@{
        lockStatus          = $lockStatus
        locked              = ($lockStatus -eq 'LOCKED')
        firewallActive      = ($fw.profilesEnabled -and $fw.effectiveRules -gt 0)
        firewallProfilesOn  = $fw.profilesEnabled
        hostsLocked         = $hl.complete
        desktopFoundCount   = $inv.desktopPaths.Count
        desktopCovered      = $desktopCovered
        cliNativeFoundCount = $inv.cliNativePaths.Count
        cliNativeCovered    = $cliNativeCovered
        cliNodeDetected     = $inv.cliNodeDetected
        cliCoverageMode     = $cliCoverageMode
        desktopCount        = @($procs.desktopPids).Count
        cliCount            = @($procs.cliPids).Count
        degradedReasons     = $degraded
    }
}

function Enable-FirewallLock([string]$Reason = 'manual') {
    $inv = Get-ClaudeTargetInventory
    if ($inv.cliNodeDetected -or ($inv.desktopPaths.Count + $inv.cliNativePaths.Count -eq 0)) {
        throw 'No complete program-rule coverage for this installation. Machine policy was left unchanged.'
    }
    # Ensure Windows Defender Firewall profiles (Domain/Private/Public) are enabled so outbound block rules take effect immediately!
    try {
        $curProfs = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)
        $offProfs = @('Domain','Private','Public' | Where-Object {
            $pName = $_
            -not ($curProfs | Where-Object { $_.Name -eq $pName -and $_.Enabled -eq $true })
        })
        if ($offProfs.Count -gt 0) {
            Set-NetFirewallProfile -Profile $offProfs -Enabled True -ErrorAction Stop
            Write-GuardLog "FW_PROFILES_AUTO_ENABLED profiles=$($offProfs -join ',')"
        }
    } catch {
        Write-GuardLog "FW_PROFILES_ENABLE_WARN:$($_.Exception.Message)"
    }
    $batchId = [Guid]::NewGuid().ToString('N').Substring(0, 8)

    # Atomic replacement: create new rules FIRST before deleting stale rules (zero unguarded gap!)
    $oldRules = @(Get-NetFirewallRule -Group $FW_GROUP -ErrorAction SilentlyContinue)
    $targets = @($inv.desktopPaths) + @($inv.cliNativePaths)
    $idx = 0
    foreach ($exe in $targets) {
        $idx++
        New-NetFirewallRule -DisplayName "WANHE Claude Guard Lockdown [$batchId] #$idx" `
            -Group $FW_GROUP -Direction Outbound -Action Block -Program $exe -Profile Any -Enabled True -ErrorAction Stop | Out-Null
    }
    New-NetFirewallRule -DisplayName $FW_DOMAIN_IP_NAME -Description "batch=$batchId" `
        -Group $FW_GROUP -Direction Outbound -Action Block -RemoteAddress '160.79.104.0/23' -Profile Any -Enabled True -ErrorAction Stop | Out-Null

    # Remove only previous-generation rules (matched by exact Name)
    foreach ($old in $oldRules) {
        try { Remove-NetFirewallRule -Name $old.Name -ErrorAction SilentlyContinue } catch {}
    }

    Set-HostsLock $true
    Write-MachineAndUserLockState 'LOCKED' $Reason
    Write-GuardLog "LOCKDOWN_ARMED batch=$batchId programRules=$idx nodeCli=$($inv.cliNodeDetected) reason=$Reason"
}

function Disable-FirewallLock {
    $rules = @(Get-NetFirewallRule -Group $FW_GROUP -ErrorAction SilentlyContinue)
    foreach ($r in $rules) {
        Remove-NetFirewallRule -Name $r.Name -ErrorAction Stop
    }
    $rem = @(Get-NetFirewallRule -Group $FW_GROUP -ErrorAction SilentlyContinue)
    if ($rem.Count -gt 0) {
        throw "防火墙锁死规则清除不完整（残留 $($rem.Count) 条）。"
    }
    Set-HostsLock $false
    Write-MachineAndUserLockState 'UNLOCKED' 'audit-passed'
    Write-GuardLog 'LOCKDOWN_RELEASED'
}

function Get-BaselineStatusObject {
    if (Test-Path -LiteralPath $BASELINE_FILE -PathType Leaf) {
        try {
            $b = [IO.File]::ReadAllText($BASELINE_FILE, [Text.Encoding]::UTF8) | ConvertFrom-Json -ErrorAction Stop
            if ($b -and $b.timeZoneId -and $b.culture) {
                $null = [TimeZoneInfo]::FindSystemTimeZoneById([string]$b.timeZoneId)
                $null = [Globalization.CultureInfo]::GetCultureInfo([string]$b.culture)
                if ([int]$b.schemaVersion -eq 2) {
                    if ($b.ownerSid -ne $CALLER_SID -or $b.ipv6Bindings -isnot [array] -or $b.ipv6Bindings.Count -eq 0) { throw 'Invalid baseline' }
                    foreach ($binding in $b.ipv6Bindings) {
                        if (-not $binding.name -or [Management.Automation.WildcardPattern]::ContainsWildcardCharacters([string]$binding.name) -or $binding.enabled -isnot [bool]) { throw 'Invalid adapter baseline' }
                    }
                    $enCnt = @($b.ipv6Bindings | Where-Object { $_.enabled -eq $true }).Count
                    $totCnt = @($b.ipv6Bindings).Count
                    $tzName = if ($b.timeZoneId -eq 'China Standard Time') { '中国标准时间' } else { [string]$b.timeZoneId }
                    return [pscustomobject]@{
                        status = 'captured'
                        text   = "$tzName · $($b.culture) · IPv6($enCnt/$totCnt)"
                        data   = $b
                    }
                }
                # v1 omits disabled bindings and ownership. Require an explicit recovery choice.
                if ([int]$b.schemaVersion -le 1) {
                    return [pscustomobject]@{status='unknown_preexisting';text='Legacy baseline lacks complete adapter state';data=$null}
                }
            }
            return [pscustomobject]@{ status = 'corrupt'; text = '基线文件损坏，还原需手动确认预设'; data = $null }
        } catch {
            return [pscustomobject]@{ status = 'corrupt'; text = '基线文件损坏，还原需手动确认预设'; data = $null }
        }
    }
    # If core script already exists without a pending marker, machine may already have been mutated by a prior installer.
    $pending = Join-Path $BASE 'launcher-setup.pending'
    $lastFix = Join-Path $BASE 'last-fix.txt'
    if ((Test-Path -LiteralPath $lastFix -PathType Leaf) -or ((Test-Path -LiteralPath (Join-Path $BASE 'claude-switch.ps1') -PathType Leaf) -and -not (Test-Path -LiteralPath $pending -PathType Leaf))) {
        return [pscustomobject]@{ status = 'unknown_preexisting'; text = '升级前未留存初始基线（还原时将提示确认目标）'; data = $null }
    }
    return [pscustomobject]@{ status = 'missing'; text = '尚未捕获（首次修复前将自动备份）'; data = $null }
}

function Save-SystemBaseline {
    $st = Get-BaselineStatusObject
    if ($st.status -eq 'captured' -or $st.status -eq 'captured_v1') {
        return [pscustomobject]@{ ok = $true; status = $st.status; text = $st.text }
    }
    if ($st.status -eq 'corrupt') {
        return [pscustomobject]@{ ok = $false; status = 'corrupt'; text = '现有 system-baseline.json 已损坏，拒绝覆盖，请先检查或人工确认。' }
    }
    if ($st.status -eq 'unknown_preexisting') {
        return [pscustomobject]@{ ok = $true; status = 'unknown_preexisting'; text = $st.text }
    }

    # Strict capture — NEVER swallow Get-NetAdapterBinding failure as an empty list!
    $tz = Get-TimeZone -ErrorAction Stop
    $culture = (Get-Culture -ErrorAction Stop).Name
    $adapters = @{}
    foreach ($a in @(Get-NetAdapter -ErrorAction Stop)) {
        $adapters[$a.Name] = [string]$a.InterfaceGuid
    }
    $bindingsRaw = @(Get-NetAdapterBinding -ComponentID ms_tcpip6 -ErrorAction Stop)
    if ($bindingsRaw.Count -eq 0) { throw '未枚举到 IPv6 绑定，已中止备份' }
    $ipv6Bindings = @()
    foreach ($bnd in $bindingsRaw) {
        $guid = if ($adapters.ContainsKey($bnd.Name)) { $adapters[$bnd.Name] } else { '' }
        $ipv6Bindings += [pscustomobject]@{
            name          = [string]$bnd.Name
            interfaceGuid = $guid
            enabled       = [bool]$bnd.Enabled
        }
    }
    $obj = [ordered]@{
        schemaVersion   = 2
        ownerSid        = $CALLER_SID
        timeZoneId      = [string]$tz.Id
        timeZoneDisplay = [string]$tz.StandardName
        culture         = [string]$culture
        ipv6Bindings    = $ipv6Bindings
        capturedAt      = (Get-Date).ToString('o')
    }
    Save-FileAtomic $BASELINE_FILE ([pscustomobject]$obj | ConvertTo-Json -Depth 5)
    Write-GuardLog "BASELINE_SAVED v2 tz=$($tz.Id) culture=$culture bindings=$($ipv6Bindings.Count)"
    $fresh = Get-BaselineStatusObject
    return [pscustomobject]@{ ok = ($fresh.status -eq 'captured'); status = $fresh.status; text = $fresh.text }
}

function Invoke-VerifiedRestoreCore([string]$Preset) {
    # STEP 1: Arm full firewall + hosts lock FIRST and verify LOCKED!
    Enable-FirewallLock 'safe-restore'
    $null = Stop-ClaudeFamilyProcesses
    $evalLock = Get-LockEvaluation
    if ($evalLock.lockStatus -ne 'LOCKED') {
        $reasons = ($evalLock.degradedReasons -join '；')
        throw "防火墙硬锁死未达到完整状态（$reasons），已中止系统还原以防漏 IP。"
    }

    # STEP 2: Kill ALL Claude Desktop & CLI processes and confirm 0 remaining!
    $rem = Stop-ClaudeFamilyProcesses
    $survCount = @($rem.desktopPids).Count + @($rem.cliPids).Count
    if ($survCount -gt 0) {
        throw "仍有未退出的进程（桌面=$(@($rem.desktopPids).Count), CLI=$(@($rem.cliPids).Count)），已中止系统还原并保持防火墙锁死。"
    }

    # STEP 3: Resolve target baseline strictly (NEVER silently fabricate China/zh-CN when missing!)
    $bState = Get-BaselineStatusObject
    $tzTarget = ''
    $cultureTarget = ''
    $v2Bindings = $null
    $v1EnabledList = $null
    $usedPreset = $false

    if ($bState.status -eq 'captured') {
        $tzTarget = [string]$bState.data.timeZoneId
        $cultureTarget = [string]$bState.data.culture
        $v2Bindings = @($bState.data.ipv6Bindings)
    } elseif ($bState.status -eq 'captured_v1') {
        $tzTarget = [string]$bState.data.timeZoneId
        $cultureTarget = [string]$bState.data.culture
        $v1EnabledList = @($bState.data.ipv6Adapters)
    } elseif ($Preset -eq 'zh-CN') {
        $tzTarget = 'China Standard Time'
        $cultureTarget = 'zh-CN'
        $usedPreset = $true
    } else {
        throw '未找到可信的初始系统基线（升级前未留存或文件损坏），拒绝猜测目标时区/IPv6；请在还原弹窗明确确认使用预设（中国标准时间 / zh-CN）后再试。'
    }

    $failures = @()
    # 3a. Restore TimeZone + readback verify
    try {
        Set-TimeZone -Id $tzTarget -ErrorAction Stop
        $actualTz = (Get-TimeZone -ErrorAction Stop).Id
        if ($actualTz -ne $tzTarget) {
            $failures += "时区回读不一致（期望 $tzTarget，实际 $actualTz）"
        }
    } catch {
        $failures += "时区还原失败：$($_.Exception.Message)"
    }

    # 3b. Restore IPv6 bindings (both enabled AND disabled states!) + readback verify
    if ($null -ne $v2Bindings) {
        $guidMap = @{}
        try {
            foreach ($ad in @(Get-NetAdapter -ErrorAction Stop)) {
                if ($ad.InterfaceGuid) { $guidMap[[string]$ad.InterfaceGuid] = [string]$ad.Name }
            }
        } catch {}

        foreach ($entry in $v2Bindings) {
            if ($entry.interfaceGuid -and -not $guidMap.ContainsKey([string]$entry.interfaceGuid)) {
                $failures += "未找到基线网卡 GUID $($entry.interfaceGuid)"; continue
            }
            $targetName = if ($entry.interfaceGuid) {
                $guidMap[[string]$entry.interfaceGuid]
            } else {
                [string]$entry.name
            }
            if (-not $targetName) { $failures += '网卡标识缺失'; continue }
            $curBind = Get-NetAdapterBinding -Name $targetName -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue | Select-Object -First 1
            if (-not $curBind) { $failures += "未找到基线网卡 $targetName"; continue }
            try {
                if ([bool]$entry.enabled) {
                    if (-not $curBind.Enabled) { Enable-NetAdapterBinding -Name $targetName -ComponentID ms_tcpip6 -Confirm:$false -ErrorAction Stop }
                } else {
                    if ($curBind.Enabled) { Disable-NetAdapterBinding -Name $targetName -ComponentID ms_tcpip6 -Confirm:$false -ErrorAction Stop }
                }
                $afterBind = Get-NetAdapterBinding -Name $targetName -ComponentID ms_tcpip6 -ErrorAction Stop | Select-Object -First 1
                if (-not $afterBind -or [bool]$afterBind.Enabled -ne [bool]$entry.enabled) {
                    $failures += "网卡 $targetName IPv6 回读不一致"
                }
            } catch {
                $failures += "网卡 $targetName IPv6 还原失败：$($_.Exception.Message)"
            }
        }
    } elseif ($null -ne $v1EnabledList) {
        foreach ($nicName in $v1EnabledList) {
            try {
                Enable-NetAdapterBinding -Name $nicName -ComponentID ms_tcpip6 -Confirm:$false -ErrorAction Stop
                    if (-not (Get-NetAdapterBinding -Name $nicName -ComponentID ms_tcpip6 -ErrorAction Stop).Enabled) { throw 'IPv6 回读失败' }
            } catch {
                $failures += "网卡 $nicName IPv6 启用失败：$($_.Exception.Message)"
            }
        }
    } elseif ($usedPreset) {
        # Explicit preset chosen by user when no baseline existed: re-enable IPv6 on Up physical adapters only
        try {
            $phys = @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' })
            foreach ($ad in $phys) {
                try {
                    Enable-NetAdapterBinding -Name $ad.Name -ComponentID ms_tcpip6 -Confirm:$false -ErrorAction Stop
                    if (-not (Get-NetAdapterBinding -Name $ad.Name -ComponentID ms_tcpip6 -ErrorAction Stop).Enabled) { throw 'IPv6 回读失败' }
                } catch {
                    $failures += "网卡 $($ad.Name) IPv6 启用失败：$($_.Exception.Message)"
                }
            }
        } catch {
            $failures += "无法枚举物理网卡 IPv6：$($_.Exception.Message)"
        }
    }

    # 3c. Flush DNS cache (honestly described as flush, not restore)
    try { Clear-DnsClientCache -ErrorAction Stop } catch { $failures += "DNS 缓存刷新失败：$($_.Exception.Message)" }

    # The non-elevated caller applies and verifies HKCU after machine success.
    if ($failures.Count -gt 0) {
        $msg = $failures -join '；'
        Write-GuardLog "SAFE_RESTORE_PARTIAL_FAIL $msg"
        throw "系统还原存在未完成项（防火墙继续保持锁死）：$msg"
    }

    Write-GuardLog "SAFE_RESTORE_DONE tz=$tzTarget culture=$cultureTarget preset=$usedPreset locked=true"
    return [pscustomobject]@{ tz = $tzTarget; culture = $cultureTarget; sameSid = ($CURRENT_SID -eq $CALLER_SID) }
}

switch ($Command) {
    'backup-baseline' {
        try {
            $res = Save-SystemBaseline
            if (-not $res.ok) {
                Emit-Line ("FAIL:" + $res.text)
                exit 1
            }
            Emit-Line ("OK:status=$($res.status)|baseline=$($res.text)")
            exit 0
        } catch {
            Emit-Line ("FAIL:原始系统基线捕获失败：" + $_.Exception.Message)
            exit 1
        }
    }
    'status-json' {
        $ev = Get-LockEvaluation
        $bState = Get-BaselineStatusObject
        $obj = [ordered]@{
            lockStatus          = $ev.lockStatus
            locked              = $ev.locked
            firewallActive      = $ev.firewallActive
            firewallProfilesOn  = $ev.firewallProfilesOn
            hostsLocked         = $ev.hostsLocked
            desktopFoundCount   = $ev.desktopFoundCount
            desktopCovered      = $ev.desktopCovered
            cliNativeFoundCount = $ev.cliNativeFoundCount
            cliNativeCovered    = $ev.cliNativeCovered
            cliNodeDetected     = $ev.cliNodeDetected
            cliCoverageMode     = $ev.cliCoverageMode
            desktopCount        = $ev.desktopCount
            cliCount            = $ev.cliCount
            degradedReasons     = @($ev.degradedReasons)
            hasBaseline         = ($bState.status -eq 'captured' -or $bState.status -eq 'captured_v1')
            baselineStatus      = $bState.status
            baselineText        = $bState.text
        }
        Emit-Line ([pscustomobject]$obj | ConvertTo-Json -Depth 4 -Compress)
        exit 0
    }
    'lock' {
        if (-not (Test-IsAdmin)) {
            Invoke-SelfElevated 'lock'
            exit $script:elevatedCode
        }
        try {
            Invoke-WithKernelMutex {
                Enable-FirewallLock 'manual-lock'
                $rem = Stop-ClaudeFamilyProcesses
                $ev = Get-LockEvaluation
                $surv = @($rem.desktopPids).Count + @($rem.cliPids).Count
                if ($surv -gt 0) {
                    Emit-Line "FAIL:防火墙规则已启用，但仍有未退出的 Claude/CLI 进程（桌面=$(@($rem.desktopPids).Count), CLI=$(@($rem.cliPids).Count)），请手动结束。"
                    exit 1
                }
                if ($ev.lockStatus -ne 'LOCKED') {
                    Emit-Line ("FAIL:锁死状态未达到完整防护：" + ($ev.degradedReasons -join '；'))
                    exit 1
                }
                Emit-Line "OK:防火墙出站硬锁死与 hosts 熔断已全部生效并验证通过，Desktop 与 CLI 进程已清零（覆盖模式：$($ev.cliCoverageMode)）。"
            }
            exit 0
        } catch {
            Emit-Line ("FAIL:" + $_.Exception.Message)
            exit 1
        }
    }
    'unlock' {
        # CRITICAL: Always run authoritative check INSIDE the elevated transaction (never trust -Elevated to skip!).
        if (-not (Test-IsAdmin)) {
            Invoke-SelfElevated 'unlock'
            exit $script:elevatedCode
        }
        try {
            Invoke-WithKernelMutex {
                if (-not (Test-Path -LiteralPath $CORE -PathType Leaf)) {
                    throw '未找到核心安检脚本，拒绝解锁。'
                }
                # Keep all Claude Desktop + CLI processes killed & all -Program firewall rules ARMED during audit!
                $rem = Stop-ClaudeFamilyProcesses
                if ((@($rem.desktopPids).Count + @($rem.cliPids).Count) -gt 0) {
                    throw '解锁前仍有运行中的 Claude/CLI 进程，已中止解锁并维持锁死。'
                }

                # All firewall and hosts blocks remain armed during preflight.
                $preLockStatus = (Get-LockEvaluation).lockStatus
                if ($preLockStatus -notin @('LOCKED','PARTIAL')) { throw '当前未处于锁死状态，无需解锁。' }
                $auditPassed = $false
                $failedNames = @()
                $psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
                $prevProf = $env:WANHE_TARGET_PROFILE
                $prevSid = $env:WANHE_CALLER_SID
                $prevLockedAudit = $env:WANHE_LOCKED_AUDIT
                $env:WANHE_LOCKED_AUDIT = '1'
                $env:WANHE_TARGET_PROFILE = $PROFILE_ROOT
                $env:WANHE_CALLER_SID = $CALLER_SID
                try {
                    $rawOut = & $psExe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $CORE check-json 2>&1
                    $checkExit = $LASTEXITCODE
                } finally {
                    $env:WANHE_TARGET_PROFILE = $prevProf
                    $env:WANHE_CALLER_SID = $prevSid
                    $env:WANHE_LOCKED_AUDIT = $prevLockedAudit
                }
                $jsonLine = @($rawOut | ForEach-Object { [string]$_ } | Where-Object { $_.Trim().StartsWith('{') }) | Select-Object -Last 1
                if ($checkExit -eq 0 -and $jsonLine) {
                    $verdict = $jsonLine | ConvertFrom-Json -ErrorAction Stop
                    if ($verdict -and $verdict.ok -is [bool] -and $verdict.ok) {
                        $auditPassed = $true
                    } elseif ($verdict -and $verdict.failed) {
                        $failedNames = @($verdict.failed)
                    }
                } elseif ($jsonLine) {
                    try {
                        $verdict = $jsonLine | ConvertFrom-Json -ErrorAction Stop
                        if ($verdict -and $verdict.failed) { $failedNames = @($verdict.failed) }
                    } catch {}
                }
                if ($env:WANHE_CANCEL_UNLOCK -and [IO.File]::Exists($env:WANHE_CANCEL_UNLOCK)) { throw 'Emergency lock cancelled unlock' }
                if (-not $auditPassed) {
                    $detail = if ($failedNames.Count -gt 0) { $failedNames -join '、' } else { '存在未通过的安检项或核心脚本返回异常' }
                    Write-GuardLog "UNLOCK_DENIED failed=$detail"
                    Emit-Line "FAIL:环境安检未通过（失败项：$detail）！已拒绝解锁，防火墙与域名锁死继续生效。"
                    exit 1
                }

                try {
                    if ((Get-LockEvaluation).lockStatus -notin @('LOCKED','PARTIAL')) { throw '锁死状态在复检中发生变化' }
                    if ($env:WANHE_CANCEL_UNLOCK -and [IO.File]::Exists($env:WANHE_CANCEL_UNLOCK)) { throw 'Emergency lock cancelled unlock' }
                    Disable-FirewallLock
                    if ((Get-LockEvaluation).lockStatus -ne 'UNLOCKED') { throw '解锁回读失败' }
                } catch {
                    $cause = $_.Exception.Message
                    Enable-FirewallLock 'unlock-rollback'
                    throw $cause
                }
                Emit-Line 'OK:环境安检已实时核验通过，防火墙与 hosts 域名锁已解除并回读确认，2 秒守卫持续在线。'
            }
            exit 0
        } catch {
            Emit-Line ("FAIL:" + $_.Exception.Message)
            exit 1
        }
    }
    'restore-system' {
        if (-not (Test-IsAdmin)) {
            Invoke-SelfElevated 'restore-system' $FallbackPreset
            if ($script:elevatedCode -ne 0) { exit $script:elevatedCode }
            exit $script:elevatedCode
        }
        try {
            Invoke-WithKernelMutex {
                $r = Invoke-VerifiedRestoreCore $FallbackPreset
                Emit-Line ("CALLER_CULTURE=" + [Globalization.CultureInfo]::GetCultureInfo($r.culture).Name)
                Emit-Line "OK:安全还原并回读验证完成！已先锁死防火墙并清零 Desktop/CLI 进程，再还原时区($($r.tz))、地区($($r.culture))与原始 IPv6 绑定并刷新 DNS 缓存；Claude/CLI 继续保持断网锁死防误触。"
            }
            exit 0
        } catch {
            Emit-Line ("FAIL:" + $_.Exception.Message)
            exit 1
        }
    }
}
