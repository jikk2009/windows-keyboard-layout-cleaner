<#
.SYNOPSIS
  守卫脚本：由计划任务以 SYSTEM 身份在开机 / 登录时运行，清理登录界面配置里的目标布局。
  一般不用手动运行；由 Install-Guard.ps1 部署到 C:\Windows\Temp\klc-guard.ps1。
#>
param(
    [string[]]$LayoutId = @('0000041c'),
    [string[]]$LangPrefix = @('sq')
)

$ErrorActionPreference = 'SilentlyContinue'
$logf = 'C:\Windows\Temp\klc-guard.log'
$changed = @()

# 1) Preload
$pre = 'HKU\.DEFAULT\Keyboard Layout\Preload'
foreach ($v in 1..12) {
    $line = (reg query $pre /v "$v" 2>$null | Out-String)
    if ($line -notmatch 'REG_SZ') { continue }
    $val = ($line -split '\s+')[3]
    foreach ($id in $LayoutId) {
        if ($val -ieq $id) { reg delete $pre /v "$v" /f 2>&1 | Out-Null; $changed += "preload/$v" }
    }
}

# 2) 语言列表 + 子键
$up = 'HKU\.DEFAULT\Control Panel\International\User Profile'
$k = [Microsoft.Win32.Registry]::Users.OpenSubKey('.DEFAULT\Control Panel\International\User Profile', $true)
if ($k) {
    $langs = @($k.GetValue('Languages'))
    $new = @()
    foreach ($l in $langs) {
        $drop = $false
        foreach ($p in $LangPrefix) { if ($l -ieq $p -or $l -like "$p-*") { $drop = $true } }
        if (-not $drop) { $new += $l }
    }
    if ($new.Count -ne $langs.Count) {
        $k.SetValue('Languages', [string[]]$new, [Microsoft.Win32.RegistryValueKind]::MultiString)
        $changed += 'languages'
    }
    $k.Close()
}
foreach ($p in $LangPrefix) {
    if (reg query "$up\$p" 2>$null) { reg delete "$up\$p" /f 2>&1 | Out-Null; $changed += "profile/$p" }
}

# 3) CTF 排序项
foreach ($id in $LayoutId) {
    if (reg query "HKU\.DEFAULT\Software\Microsoft\CTF\SortOrder\AssemblyItem\0x$id" 2>$null) {
        reg delete "HKU\.DEFAULT\Software\Microsoft\CTF\SortOrder\AssemblyItem\0x$id" /f 2>&1 | Out-Null
        $changed += 'ctf-assembly'
    }
}
$so = [Microsoft.Win32.Registry]::Users.OpenSubKey('.DEFAULT\Software\Microsoft\CTF\SortOrder\Language', $true)
if ($so) {
    foreach ($n in @($so.GetValueNames())) {
        $val = [string]$so.GetValue($n)
        foreach ($id in $LayoutId) { if ($val -ieq $id) { $so.DeleteValue($n); $changed += "ctf-sort/$n" } }
    }
    $so.Close()
}

if ($changed.Count -gt 0) {
    Add-Content -Path $logf -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  cleaned: ' + ($changed -join ', ')) -Encoding utf8
}
