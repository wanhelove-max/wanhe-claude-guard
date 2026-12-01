# Legacy entry point for the portable Windows distribution.
# Start the standard-user UI so baseline capture precedes any repair.
$ErrorActionPreference = 'Stop'
if (([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Open WANHE-ClaudeGuard.exe from a standard-user session.'
}
$launcher = Join-Path $PSScriptRoot '..\..\WANHE-ClaudeGuard.exe'
if (-not [IO.File]::Exists($launcher)) { throw 'Build Source\Build.ps1 first.' }
Start-Process -FilePath ([IO.Path]::GetFullPath($launcher))
