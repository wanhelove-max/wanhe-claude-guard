# SPDX-License-Identifier: AGPL-3.0-only
# Modified by WANHE AI on 2026-12-01 — WANHE Claude Guard v2.0.0 build script
param([string]$OutputPath = (Join-Path $PSScriptRoot '..\WANHE-ClaudeGuard.exe'))
$ErrorActionPreference = 'Stop'

$compiler = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'csc.exe'
if (-not (Test-Path -LiteralPath $compiler -PathType Leaf)) {
    $compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
}
if (-not (Test-Path -LiteralPath $compiler -PathType Leaf)) { throw 'Windows .NET Framework C# compiler not found.' }

$libsDir = Join-Path $PSScriptRoot 'libs'
$outFull = [IO.Path]::GetFullPath($OutputPath)
$outDir = Split-Path -Parent $outFull
if (-not (Test-Path -LiteralPath $outDir -PathType Container)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

# Stage BOM-normalized PowerShell scripts in a temp folder so Build.ps1 NEVER mutates tracked source files in-place!
$stageDir = Join-Path $env:TEMP ('wanhe-build-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $stageDir | Out-Null
$utf8Bom = New-Object System.Text.UTF8Encoding($true)

try {
    foreach ($name in @('claude-switch.ps1', 'claude-bodyguard.ps1', 'wanhe-lockdown.ps1')) {
        $srcFp = Join-Path $PSScriptRoot "windows\$name"
        $dstFp = Join-Path $stageDir $name
        $tokens = $null; $errors = $null
        [void][Management.Automation.Language.Parser]::ParseFile($srcFp, [ref]$tokens, [ref]$errors)
        if ($errors.Count) { throw "$name syntax error: $($errors[0].Message)" }
        $text = [IO.File]::ReadAllText($srcFp, [Text.Encoding]::UTF8)
        [IO.File]::WriteAllText($dstFp, $text, $utf8Bom)
    }

    # Copy official Microsoft.Web.WebView2 1.0.2903.40 redistributable DLLs + THIRD-PARTY-NOTICES.txt beside the compiled EXE
    foreach ($file in @('Microsoft.Web.WebView2.Core.dll', 'Microsoft.Web.WebView2.WinForms.dll', 'WebView2Loader.dll', 'THIRD-PARTY-NOTICES.txt')) {
        $srcLib = Join-Path $libsDir $file
        if (-not (Test-Path -LiteralPath $srcLib -PathType Leaf)) { throw "Missing release dependency: $file" }
        if (-not [IO.File]::Exists((Join-Path $outDir $file)) -or -not [Linq.Enumerable]::SequenceEqual([byte[]][IO.File]::ReadAllBytes($srcLib), [byte[]][IO.File]::ReadAllBytes((Join-Path $outDir $file)))) {
            Copy-Item -LiteralPath $srcLib -Destination (Join-Path $outDir $file) -Force
        }
    }

    $tmpExe = "$outFull." + [Guid]::NewGuid().ToString('N') + '.tmp'
    $arguments = @(
        '/nologo', '/langversion:5', '/target:winexe', '/optimize+', '/platform:x64', '/codepage:65001'
        ('/win32manifest:' + (Join-Path $PSScriptRoot 'app.manifest'))
        '/reference:System.Windows.Forms.dll'
        '/reference:System.Drawing.dll'
        '/reference:System.Web.Extensions.dll'
        ('/reference:' + (Join-Path $libsDir 'Microsoft.Web.WebView2.Core.dll'))
        ('/reference:' + (Join-Path $libsDir 'Microsoft.Web.WebView2.WinForms.dll'))
        ('/out:' + $tmpExe)
        ('/resource:' + (Join-Path $stageDir 'claude-switch.ps1') + ',claude-switch.ps1')
        ('/resource:' + (Join-Path $stageDir 'claude-bodyguard.ps1') + ',claude-bodyguard.ps1')
        ('/resource:' + (Join-Path $stageDir 'wanhe-lockdown.ps1') + ',wanhe-lockdown.ps1')
        ('/resource:' + (Join-Path $PSScriptRoot 'ui\index.html') + ',ui-index.html')
        ('/resource:' + (Join-Path $PSScriptRoot 'VERSION') + ',VERSION')
        (Join-Path $PSScriptRoot 'Launcher.cs')
    )
    & $compiler @arguments
    if ($LASTEXITCODE -ne 0) { throw "Compiler exited with $LASTEXITCODE." }

    if (Test-Path -LiteralPath $outFull -PathType Leaf) {
        [IO.File]::Replace($tmpExe, $outFull, [NullString]::Value, $true)
    } else {
        Move-Item -LiteralPath $tmpExe -Destination $outFull -Force
    }
    Write-Host "BUILD OK: $outFull"
} finally {
    if ($tmpExe -and [IO.File]::Exists($tmpExe)) { [IO.File]::Delete($tmpExe) }
    foreach ($name in @('claude-switch.ps1', 'claude-bodyguard.ps1', 'wanhe-lockdown.ps1')) { [IO.File]::Delete((Join-Path $stageDir $name)) }
    [IO.Directory]::Delete($stageDir)
}
