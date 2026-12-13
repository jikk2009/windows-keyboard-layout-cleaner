<#
.SYNOPSIS
  部署「开机 + 登录」守卫任务（SYSTEM 身份），防止目标布局被 LogonUI 写回。
  需管理员权限。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Install-Guard.ps1 -LayoutId 0000041c
#>
param(
    [string[]]$LayoutId = @('0000041c'),
    [string[]]$LangPrefix = @('sq')
)
$ErrorActionPreference = 'Stop'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Write-Host '请右键「以管理员身份运行」。' -ForegroundColor Red; exit 1 }

$src = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'Guard.ps1'
$dst = 'C:\Windows\Temp\klc-guard.ps1'

$body = Get-Content $src -Raw
$body += "`r`n# 由 Install-Guard 注入`r`n"
$body += ('$LayoutId = @(' + (($LayoutId | ForEach-Object { "'$_'" }) -join ',') + ')`r`n')
$body += ('$LangPrefix = @(' + (($LangPrefix | ForEach-Object { "'$_'" }) -join ',') + ')`r`n')
Set-Content -Path $dst -Value $body -Encoding UTF8

$tr = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $dst + '"'
schtasks /create /tn '\KeyboardLayoutGuard_Boot'  /tr $tr /sc onstart  /ru SYSTEM /rl HIGHEST /f | Out-Null
schtasks /create /tn '\KeyboardLayoutGuard_Logon' /tr $tr /sc onlogon /ru SYSTEM /rl HIGHEST /f | Out-Null
Write-Host '已安装 \KeyboardLayoutGuard_Boot 与 \KeyboardLayoutGuard_Logon'
Write-Host ('守卫脚本：' + $dst)
Write-Host '日志：C:\Windows\Temp\klc-guard.log'
