# SPDX-License-Identifier: AGPL-3.0-only
param([string]$OutputPath = (Join-Path $PSScriptRoot '..\WANHE-ClaudeGuard.exe'))
$ErrorActionPreference = 'Stop'

# Ensure UTF-8 with BOM on embedded PowerShell scripts so Windows PowerShell 5.1 parses CJK cleanly.
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
foreach ($name in @('claude-switch.ps1', 'claude-bodyguard.ps1', 'wanhe-lockdown.ps1')) {
    $fp = Join-Path $PSScriptRoot "windows\$name"
    $raw = [IO.File]::ReadAllBytes($fp)
    if (-not ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)) {
        $text = [Text.Encoding]::UTF8.GetString($raw)
        [IO.File]::WriteAllText($fp, $text, $utf8Bom)
    }
}

$compiler = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'csc.exe'
if (-not (Test-Path -LiteralPath $compiler -PathType Leaf)) {
    $compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
}
if (-not (Test-Path -LiteralPath $compiler -PathType Leaf)) { throw 'Windows .NET Framework C# compiler not found.' }

$libsDir = Join-Path $PSScriptRoot 'libs'
$outFull = [IO.Path]::GetFullPath($OutputPath)
$outDir = Split-Path -Parent $outFull

# Copy official Microsoft.Web.WebView2 redistributable DLLs beside the compiled EXE
foreach ($dll in @('Microsoft.Web.WebView2.Core.dll', 'Microsoft.Web.WebView2.WinForms.dll', 'WebView2Loader.dll')) {
    Copy-Item -LiteralPath (Join-Path $libsDir $dll) -Destination (Join-Path $outDir $dll) -Force
}

$arguments = @(
    '/nologo', '/target:winexe', '/optimize+', '/platform:x64', '/codepage:65001'
    ('/win32manifest:' + (Join-Path $PSScriptRoot 'app.manifest'))
    '/reference:System.Windows.Forms.dll'
    '/reference:System.Drawing.dll'
    '/reference:System.Web.Extensions.dll'
    ('/reference:' + (Join-Path $libsDir 'Microsoft.Web.WebView2.Core.dll'))
    ('/reference:' + (Join-Path $libsDir 'Microsoft.Web.WebView2.WinForms.dll'))
    ('/out:' + $outFull)
    ('/resource:' + (Join-Path $PSScriptRoot 'windows\claude-switch.ps1') + ',claude-switch.ps1')
    ('/resource:' + (Join-Path $PSScriptRoot 'windows\claude-bodyguard.ps1') + ',claude-bodyguard.ps1')
    ('/resource:' + (Join-Path $PSScriptRoot 'windows\wanhe-lockdown.ps1') + ',wanhe-lockdown.ps1')
    ('/resource:' + (Join-Path $PSScriptRoot 'ui\index.html') + ',ui-index.html')
    ('/resource:' + (Join-Path $PSScriptRoot 'VERSION') + ',VERSION')
    (Join-Path $PSScriptRoot 'Launcher.cs')
)
& $compiler @arguments
if ($LASTEXITCODE -ne 0) { throw "Compiler exited with $LASTEXITCODE." }
Write-Host "BUILD OK: $outFull"
