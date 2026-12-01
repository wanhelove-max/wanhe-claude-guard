# SPDX-License-Identifier: AGPL-3.0-only
# Modified by WANHE AI on 2026-12-01 — WANHE Claude Guard v2.0.0
# Background polling guard (2s interval after each check): terminates Claude Desktop & Claude Code CLI
# whenever machine/user lockdown is active (LOCKED/PARTIAL) OR proxy kernel/TUN drops offline.
$ErrorActionPreference = 'SilentlyContinue'
$GUARD_VERSION = '2.0.0'
$BASE = Join-Path $env:USERPROFILE '.claude-switcher'
$LOG = Join-Path $BASE 'bodyguard.log'
$LOCK_FILE = Join-Path $BASE 'lockdown.state'
$MACHINE_LOCK_FILE = Join-Path $env:ProgramData 'WANHE-ClaudeGuard\lockdown.json'
$HEARTBEAT_FILE = Join-Path $BASE 'bodyguard-heartbeat.json'
function Get-FileSha256Hex([string]$Path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [IO.File]::ReadAllBytes($Path)
        return ([BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', ''))
    } finally { $sha.Dispose() }
}

$SELF_HASH = ''
try {
    if ($PSCommandPath -and (Test-Path -LiteralPath $PSCommandPath)) {
        $SELF_HASH = Get-FileSha256Hex $PSCommandPath
    }
} catch {}

New-Item -ItemType Directory -Force -Path $BASE | Out-Null

$modeFile = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'proxy-mode.txt' } else { '' }
if (-not $modeFile -or -not (Test-Path -LiteralPath $modeFile)) { $modeFile = Join-Path $BASE 'proxy-mode.txt' }
$PROXY_MODE = if (Test-Path -LiteralPath $modeFile) { (Get-Content -LiteralPath $modeFile -Raw).Trim() } else { 'clash-verge' }
if (-not $PROXY_MODE) { $PROXY_MODE = 'clash-verge' }

function Write-Heartbeat([bool]$Alive, [string]$LockState) {
    try {
        $hb = [ordered]@{
            ts        = ([DateTime]::UtcNow.ToString('o'))
            version   = $GUARD_VERSION
            scriptSha = $SELF_HASH
            pid       = $PID
            mode      = $PROXY_MODE
            alive     = $Alive
            lockState = $LockState
        }
        $tmp = "$HEARTBEAT_FILE.$PID.tmp"
        [IO.File]::WriteAllText($tmp, ([pscustomobject]$hb | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding($false)))
        if (Test-Path -LiteralPath $HEARTBEAT_FILE) {
            [IO.File]::Replace($tmp, $HEARTBEAT_FILE, [NullString]::Value, $true)
        } else {
            Move-Item -LiteralPath $tmp -Destination $HEARTBEAT_FILE -Force -ErrorAction SilentlyContinue
        }
    } catch {}
}

function Get-EffectiveLockState {
    # Machine-wide ProgramData lock takes precedence over per-user state (supports alternate-account UAC!)
    if (Test-Path -LiteralPath $MACHINE_LOCK_FILE -PathType Leaf) {
        try {
            $obj = [IO.File]::ReadAllText($MACHINE_LOCK_FILE, [Text.Encoding]::UTF8) | ConvertFrom-Json -ErrorAction Stop
            if ($obj -and $obj.state) {
                $st = ([string]$obj.state).Trim().ToUpperInvariant()
                if ($st -eq 'LOCKED' -or $st -eq 'PARTIAL') { return $st }
                if ($st -ne 'UNLOCKED') { return 'PARTIAL' }
                return 'UNLOCKED'
            } else { return 'PARTIAL' }
        } catch { return 'PARTIAL' }
    }
    if (Test-Path -LiteralPath $LOCK_FILE -PathType Leaf) {
        try {
            $st = ([IO.File]::ReadAllText($LOCK_FILE, [Text.Encoding]::UTF8)).Trim().ToUpperInvariant()
            if ($st -eq 'LOCKED' -or $st -eq 'PARTIAL') { return $st }
            if ($st -ne 'UNLOCKED') { return 'PARTIAL' }
        } catch { return 'PARTIAL' }
    }
    return 'UNLOCKED'
}

function Get-TunStatus {
    try {
        $indices = @(Get-NetAdapter -ErrorAction Stop | Where-Object {
            $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Tailscale' -and $_.Name -notmatch 'Tailscale' -and
            ($_.InterfaceDescription -match 'TAP|TUN|WireGuard|Wintun|VPN|Mihomo|Clash|Sing-box|Meta' -or $_.Name -match 'Wintun|Mihomo|Clash|sing-box|singbox')
        } | Select-Object -ExpandProperty ifIndex)
        if ($indices.Count -gt 0) {
            foreach ($address in '1.1.1.1','208.67.222.222') {
                $route = @(Find-NetRoute -RemoteIPAddress $address -ErrorAction Stop | Where-Object { $_.DestinationPrefix })
                if ($route.Count -ne 1 -or $indices -notcontains $route[0].InterfaceIndex) {
                    return @{ up = $false; detail = '有效 IPv4 路由未走代理网卡' }
                }
            }
            return @{ up = $true; detail = '有效 IPv4 路由已核验' }
        }
    } catch {}
    return @{ up = $false; detail = '无法确认代理网卡或有效路由' }
}

function Test-ClientAlive {
    switch ($PROXY_MODE) {
        'clash-verge' { return [bool](Get-Process -Name 'verge-mihomo' -ErrorAction SilentlyContinue) }
        # Require FlClashCore kernel (GUI window FlClash alone does NOT route traffic!)
        'flclash'     { return [bool](Get-Process -Name 'FlClashCore' -ErrorAction SilentlyContinue) }
        'sing-box'    { return [bool](Get-Process -Name 'sing-box' -ErrorAction SilentlyContinue) }
        'clashx'      { return [bool](Get-Process -Name 'ClashX' -ErrorAction SilentlyContinue) }
        'surge'       { return [bool](Get-Process -Name 'Surge' -ErrorAction SilentlyContinue) }
        'wireguard'   { return [bool](Get-Service -Name 'WireGuardTunnel*' -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running') }
        'other'       { return $true }
        # In auto mode, require at least one known proxy kernel/service (mirrors claude-switch.ps1!)
        'auto' {
            if (Get-Process -Name 'verge-mihomo','FlClashCore','sing-box','ClashX','Surge' -ErrorAction SilentlyContinue) { return $true }
            return [bool](Get-Service -Name 'WireGuardTunnel*' -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running')
        }
        default       { return [bool](Get-Process -Name 'verge-mihomo' -ErrorAction SilentlyContinue) }
    }
}

function Stop-AllClaudeTargets([string]$Reason) {
    $desktopKilled = 0
    $cliKilled = 0
    $mySession = (Get-Process -Id $PID).SessionId

    $procs = @(Get-CimInstance Win32_Process -Filter "Name='Claude.exe' OR Name='claude.exe' OR Name='node.exe' OR Name='bun.exe' OR Name='deno.exe'" -ErrorAction SilentlyContinue)
    foreach ($pr in $procs) {
        if ([int]$pr.SessionId -ne $mySession) { continue }
        $pidItem = [int]$pr.ProcessId
        $nm = [string]$pr.Name
        $exe = [string]$pr.ExecutablePath
        $cmd = [string]$pr.CommandLine
        $isDesktop = $false
        $isCli = $false

        if ($nm -ieq 'claude.exe') {
            if ($exe -match '(?i)AnthropicClaude|WindowsApps.*Claude|\\Programs\\Claude\\Claude\.exe' -or ($nm -ceq 'Claude.exe' -and $exe -notmatch '(?i)\\\.local\\bin|\\\.claude|claude-code')) {
                $isDesktop = $true
            } else {
                $isCli = $true
            }
        } elseif ($cmd -match '(?i)^\s*(?:"[^"]+"|\S+)\s+(?:"[^"]*[\\/]@anthropic-ai[\\/]claude-code[\\/]cli\.m?js"|[^\s"]*[\\/]@anthropic-ai[\\/]claude-code[\\/]cli\.m?js)(?:\s|$)') {
            # Surgical Claude Code CLI match only (never kill unrelated Node apps using @anthropic-ai/sdk!)
            $isCli = $true
        }

        if ($isDesktop -or $isCli) {
            try {
                Stop-Process -Id $pidItem -Force -ErrorAction Stop
                Start-Sleep -Milliseconds 60
                if (-not (Get-Process -Id $pidItem -ErrorAction SilentlyContinue)) {
                    if ($isDesktop) { $desktopKilled++ } else { $cliKilled++ }
                }
            } catch {}
        }
    }

    $parts = @()
    if ($desktopKilled -gt 0) { $parts += "ClaudeDesktop($desktopKilled)" }
    if ($cliKilled -gt 0) { $parts += "ClaudeCodeCLI($cliKilled)" }
    if ($parts.Count -gt 0) {
        "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [$Reason] 已自动熔断终止: $($parts -join ', ')" | Out-File -Append -Encoding utf8 $LOG
    }
}

$offline = $false
while ($true) {
    if (Test-Path -LiteralPath $modeFile) {
        $currentMode = (Get-Content -LiteralPath $modeFile -Raw).Trim()
        if ($currentMode) { $script:PROXY_MODE = $currentMode }
    }

    $lockState = Get-EffectiveLockState
    if ($lockState -eq 'LOCKED' -or $lockState -eq 'PARTIAL') {
        Write-Heartbeat $false $lockState
        Stop-AllClaudeTargets 'LOCKDOWN_BLOCK'
        Start-Sleep -Seconds 2
        continue
    }

    $tun = Get-TunStatus
    $clientUp = Test-ClientAlive
    $alive = $tun.up -and $clientUp
    if ($alive -and ($PROXY_MODE -in @('clash-verge','flclash') -or ($PROXY_MODE -eq 'auto' -and [bool](Get-Process -Name 'verge-mihomo','FlClashCore' -ErrorAction SilentlyContinue)))) {
        # Only query Clash controller policy when running a Clash-family client; sing-box/WireGuard/other rely on verified TUN routing above.
        $shell = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $verdict = @(& $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $BASE 'claude-switch.ps1') guard-policy 2>$null)
        $alive = $LASTEXITCODE -eq 0 -and $verdict.Count -eq 1 -and $verdict[0] -cmatch '^规则置顶=ok(?::|$)'
    }
    Write-Heartbeat $alive $lockState

    if (-not $alive) {
        if (-not $offline) {
            $clientState = if ($PROXY_MODE -eq 'other') { '跳过(仅TUN)' } elseif ($clientUp) { '在线' } else { '离线' }
            "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') 代理离线(模式=$PROXY_MODE, TUN=$($tun.detail), 客户端=$clientState)" | Out-File -Append -Encoding utf8 $LOG
            $offline = $true
        }
        Stop-AllClaudeTargets 'PROXY_TUN_OFFLINE'
    } else {
        $offline = $false
    }
    Start-Sleep -Seconds 2
}
