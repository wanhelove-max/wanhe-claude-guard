# SPDX-License-Identifier: AGPL-3.0-only
# WANHE Claude Guard v2.0 后台急停保镖 (Windows)
# 2 秒高频巡检：在 LOCKED 锁死态 或 代理内核/TUN 掉线时，同时强杀 Claude 桌面版 + Claude Code CLI
$ErrorActionPreference = 'SilentlyContinue'
$BASE = Join-Path $env:USERPROFILE '.claude-switcher'
$LOG = Join-Path $BASE 'bodyguard.log'
$LOCK_FILE = Join-Path $BASE 'lockdown.state'
New-Item -ItemType Directory -Force -Path $BASE | Out-Null

$modeFile = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'proxy-mode.txt' } else { '' }
if (-not $modeFile -or -not (Test-Path $modeFile)) { $modeFile = Join-Path $BASE 'proxy-mode.txt' }
$PROXY_MODE = if (Test-Path $modeFile) { (Get-Content $modeFile -Raw).Trim() } else { 'clash-verge' }
if (-not $PROXY_MODE) { $PROXY_MODE = 'clash-verge' }

function Get-TunStatus {
    if (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -like '198.18.*' }) {
        return @{ up = $true; detail = '198.18 假IP段' }
    }
    $nic = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and ($_.InterfaceDescription -match 'TAP|TUN|WireGuard|Wintun|VPN|Tailscale') }
    if ($nic) { return @{ up = $true; detail = '通用虚拟网卡' } }
    return @{ up = $false; detail = '不在线' }
}

function Test-ClientAlive {
    switch ($PROXY_MODE) {
        'clash-verge' { return [bool](Get-Process -Name 'verge-mihomo' -ErrorAction SilentlyContinue) }
        'flclash'     { return [bool](Get-Process -Name 'FlClashCore','FlClash' -ErrorAction SilentlyContinue) }
        'sing-box'    { return [bool](Get-Process -Name 'sing-box' -ErrorAction SilentlyContinue) }
        'clashx'      { return [bool](Get-Process -Name 'ClashX' -ErrorAction SilentlyContinue) }
        'surge'       { return [bool](Get-Process -Name 'Surge' -ErrorAction SilentlyContinue) }
        'wireguard'   { return [bool](Get-Service -Name 'WireGuardTunnel*' -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running') }
        'auto'        { return $true }
        'other'       { return $true }
        default       { return [bool](Get-Process -Name 'verge-mihomo' -ErrorAction SilentlyContinue) }
    }
}

function Stop-AllClaudeTargets([string]$Reason) {
    $killed = @()
    # 1. Claude Desktop + Native claude.exe
    $direct = Get-Process -Name 'Claude' -ErrorAction SilentlyContinue
    if ($direct) {
        $direct | Stop-Process -Force -ErrorAction SilentlyContinue
        $killed += "Claude($($direct.Count))"
    }
    # 2. Node/Bun/Deno running @anthropic-ai/claude-code CLI
    $cliProcs = Get-CimInstance Win32_Process -Filter "Name='node.exe' OR Name='bun.exe' OR Name='deno.exe' OR Name='claude.exe'" -ErrorAction SilentlyContinue
    $cliHit = 0
    foreach ($pr in $cliProcs) {
        $cmd = [string]$pr.CommandLine
        $nm = [string]$pr.Name
        if ($nm -ieq 'claude.exe' -or $cmd -match '@anthropic-ai[\\/]+claude-code|claude-code[\\/]+cli|node_modules[\\/]+@anthropic-ai|bin[\\/]+claude(\.js|\.cmd)?\b') {
            Stop-Process -Id $pr.ProcessId -Force -ErrorAction SilentlyContinue
            $cliHit++
        }
    }
    if ($cliHit -gt 0) { $killed += "ClaudeCodeCLI($cliHit)" }
    if ($killed.Count -gt 0) {
        "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [$Reason] 已自动熔断终止: $($killed -join ', ')" | Out-File -Append -Encoding utf8 $LOG
    }
}

$offline = $false
while ($true) {
    if (Test-Path $modeFile) {
        $currentMode = (Get-Content $modeFile -Raw).Trim()
        if ($currentMode) { $script:PROXY_MODE = $currentMode }
    }
    $lockState = if (Test-Path $LOCK_FILE) { (Get-Content $LOCK_FILE -Raw).Trim() } else { '' }
    if ($lockState -eq 'LOCKED') {
        Stop-AllClaudeTargets 'LOCKDOWN_BLOCK'
        Start-Sleep -Seconds 2
        continue
    }

    $tun = Get-TunStatus
    $clientUp = Test-ClientAlive
    $alive = $tun.up -and $clientUp

    if (-not $alive) {
        if (-not $offline) {
            $clientState = if ($PROXY_MODE -eq 'auto' -or $PROXY_MODE -eq 'other') { '跳过(仅TUN)' } elseif ($clientUp) { '在线' } else { '离线' }
            "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') 代理离线(模式=$PROXY_MODE, TUN=$($tun.detail), 客户端=$clientState)" | Out-File -Append -Encoding utf8 $LOG
            $offline = $true
        }
        Stop-AllClaudeTargets 'PROXY_TUN_OFFLINE'
    } else {
        $offline = $false
    }
    Start-Sleep -Seconds 2
}
