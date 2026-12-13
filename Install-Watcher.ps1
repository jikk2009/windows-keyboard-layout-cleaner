<#
.SYNOPSIS
  给小白的「会话级监视器」安装器：把 Watch-KeyboardLayout.ps1 装到用户目录并设为开机自启（隐藏窗口）。
#>
$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot 'Watch-KeyboardLayout.ps1'
if (-not (Test-Path $src)) { Write-Host '找不到 Watch-KeyboardLayout.ps1' -ForegroundColor Red; exit 1 }

$dir = Join-Path $env:LOCALAPPDATA 'KeyboardLayoutCleaner'
New-Item -ItemType Directory -Path $dir -Force | Out-Null
$dst = Join-Path $dir 'Watch-KeyboardLayout.ps1'
Copy-Item $src $dst -Force

$cmd = 'powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f $dst
Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'KeyboardLayoutWatch' -Value $cmd
Start-Process -FilePath 'powershell.exe' -ArgumentList ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f $dst) -WindowStyle Hidden
Write-Host ''
Write-Host '监视器已安装并启动（开机自动运行，不弹窗）。' -ForegroundColor Green
