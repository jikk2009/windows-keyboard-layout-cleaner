<#
.SYNOPSIS
  卸载 KeyboardLayoutCleaner 的守卫任务与自启项（需管理员）。
#>
$ErrorActionPreference = 'Continue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Write-Host '请右键「以管理员身份运行」。' -ForegroundColor Red; exit 1 }

$tasks = @('\KeyboardLayoutGuard_Boot', '\KeyboardLayoutGuard_Logon')
foreach ($t in $tasks) {
    schtasks /delete /tn $t /f 2>&1 | Out-Null
    Write-Host "已删除计划任务 $t"
}

$runKeys = @('DshHklWatch', 'KeyboardLayoutWatch')
foreach ($r in $runKeys) {
    reg delete 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' /v $r /f 2>&1 | Out-Null
}
Write-Host '已删除自启项'

$killed = 0
foreach ($p in (Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue)) {
    if ($p.CommandLine -and $p.CommandLine -match 'Watch-KeyboardLayout') {
        Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
        $killed++
    }
}
foreach ($p in (Get-Process -Name DshHklWatch -ErrorAction SilentlyContinue)) {
    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
    $killed++
}
Write-Host "已结束 $killed 个监视进程"

foreach ($f in @('C:\Windows\Temp\klc-guard.ps1', 'C:\Windows\Temp\dsh-input-guard.log')) {
    Remove-Item $f -Force -ErrorAction SilentlyContinue
}
Write-Host ''
Write-Host '已卸载。要恢复注册表，请导入脚本目录 backup\<时间戳>\ 下的 .reg 文件。'
