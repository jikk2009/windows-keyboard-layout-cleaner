<#
.SYNOPSIS
  一键清理「设置里没有、Win+Space 却一直出现」的键盘布局（默认靶子：0000041c 阿尔巴尼亚语）。

.DESCRIPTION
  清理三处：
    1) HKU\.DEFAULT（登录界面/默认用户）的 Preload、语言列表、CTF 排序项
    2) HKLM\...\SystemProtectedUserData\<SID>\AnyoneRead\LanguageProfile（LogonUI 的持久来源）
    3) C:\Users\Default\NTUSER.DAT（新建用户模板）
  可选 -InstallGuard 部署开机/登录守卫任务。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Clean-KeyboardLayout.ps1 -InstallGuard
#>
[CmdletBinding()]
param(
    [string[]]$LayoutId = @('0000041c'),
    [switch]$InstallGuard
)

$ErrorActionPreference = 'Stop'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Write-Host '请右键「以管理员身份运行」。' -ForegroundColor Red; exit 1 }

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$bak  = Join-Path $root ('backup\' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $bak -Force | Out-Null
$logFile = Join-Path $bak 'clean.log'

function Log([string]$m) {
    $line = '[' + (Get-Date -Format 'HH:mm:ss') + '] ' + $m
    Write-Host $line
    Add-Content -Path $logFile -Value $line -Encoding utf8
}

# 布局 ID -> 语言前缀（0000041c -> sq）
function Get-LangPrefix([string]$id) {
    try {
        $lcid = [Convert]::ToInt32($id.Substring([Math]::Max(0, $id.Length - 4)), 16)
        return ([System.Globalization.CultureInfo]::GetCultureInfo($lcid).Name -split '-')[0]
    } catch { return $null }
}

$prefixes = @()
foreach ($id in $LayoutId) {
    $p = Get-LangPrefix $id
    if ($p) { $prefixes += $p; Log "目标 $id -> 语言前缀 '$p'" }
}

# ---------- 1) HKU\.DEFAULT ----------
Log '== 清理 HKU\.DEFAULT =='
reg export 'HKU\.DEFAULT\Keyboard Layout' (Join-Path $bak 'DEFAULT-KeyboardLayout.reg') /y 2>&1 | Out-Null
reg export 'HKU\.DEFAULT\Control Panel\International\User Profile' (Join-Path $bak 'DEFAULT-UserProfile.reg') /y 2>&1 | Out-Null

$pre = 'HKU\.DEFAULT\Keyboard Layout\Preload'
$keep = @()
foreach ($v in 1..12) {
    $line = (reg query $pre /v "$v" 2>$null | Out-String)
    if ($line -notmatch 'REG_SZ') { continue }
    $val = ($line -split '\s+')[3]
    $hit = $false
    foreach ($id in $LayoutId) { if ($val -ieq $id) { $hit = $true } }
    if ($hit) { Log "  删除 Preload $v = $val" } else { $keep += $val }
}
for ($i = 0; $i -lt 12; $i++) { reg delete $pre /v ($i + 1) /f 2>&1 | Out-Null }
for ($i = 0; $i -lt $keep.Count; $i++) { reg add $pre /v ($i + 1) /t REG_SZ /d $keep[$i] /f 2>&1 | Out-Null }
Log ('  保留布局: ' + ($keep -join ', '))

$users = [Microsoft.Win32.Registry]::Users
$base = $users.OpenSubKey('.DEFAULT', $true)
if ($base) {
    $k = $base.OpenSubKey('Control Panel\International\User Profile', $true)
    if ($k) {
        $langs = @($k.GetValue('Languages')); $new = @()
        foreach ($l in $langs) {
            $drop = $false
            foreach ($p in $prefixes) { if ($l -ieq $p -or $l -like "$p-*") { $drop = $true } }
            if ($drop) { Log "  语言列表移除 $l" } else { $new += $l }
        }
        $k.SetValue('Languages', [string[]]$new, [Microsoft.Win32.RegistryValueKind]::MultiString)
        $k.Close()
        Log ('  语言列表: ' + ($new -join ', '))
    }
    foreach ($p in $prefixes) {
        try { $base.DeleteSubKeyTree("Control Panel\International\User Profile\$p", $false); Log "  删除 User Profile\$p" } catch { }
    }
    foreach ($id in $LayoutId) {
        try { $base.DeleteSubKeyTree("Software\Microsoft\CTF\SortOrder\AssemblyItem\0x$id", $false); Log "  删除 CTF 项 0x$id" } catch { }
    }
    $so = $base.OpenSubKey('Software\Microsoft\CTF\SortOrder\Language', $true)
    if ($so) {
        foreach ($n in @($so.GetValueNames())) {
            $val = [string]$so.GetValue($n)
            foreach ($id in $LayoutId) { if ($val -ieq $id) { $so.DeleteValue($n); Log "  删除 CTF 排序 $n" } }
        }
        $so.Close()
    }
    $base.Close()
}

# ---------- 2) SystemProtectedUserData ----------
Log '== 扫描 SystemProtectedUserData =='
$lm = [Microsoft.Win32.Registry]::LocalMachine
$spRoot = 'SOFTWARE\Microsoft\Windows\CurrentVersion\SystemProtectedUserData'
$sp = $lm.OpenSubKey($spRoot, $true)
if ($sp) {
    foreach ($sid in $sp.GetSubKeyNames()) {
        $lpPath = "$sid\AnyoneRead\LanguageProfile"
        $lp = $lm.OpenSubKey("$spRoot\$lpPath", $false)
        if (-not $lp) { continue }
        $prof = [string]$lp.GetValue('Profile')
        $lp.Close()
        $hit = $false
        foreach ($id in $LayoutId) { if ($prof -match [regex]::Escape($id)) { $hit = $true } }
        foreach ($p in $prefixes) { if ($prof -match ('@' + [regex]::Escape($p) + '@')) { $hit = $true } }
        if ($hit) {
            reg export ("HKLM\$spRoot\$lpPath") (Join-Path $bak ("Protected-$sid.reg")) /y 2>&1 | Out-Null
            try { $sp.DeleteSubKeyTree($lpPath, $false); Log "  已删除 SID $sid 的 LanguageProfile" }
            catch { Log "  删除失败(ACL)：$sid —— 需要 SYSTEM 权限，见 README「受保护项删不掉」" }
        }
    }
    $sp.Close()
}

# ---------- 3) 新建用户模板 ----------
Log '== 清理 C:\Users\Default\NTUSER.DAT =='
$def = 'C:\Users\Default\NTUSER.DAT'
if (Test-Path $def) {
    Copy-Item $def (Join-Path $bak 'NTUSER.DAT.bak') -Force
    reg load 'HKU\KLCleanTmp' $def 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $pre2 = 'HKU\KLCleanTmp\Keyboard Layout\Preload'
        foreach ($v in 1..12) {
            $line = (reg query $pre2 /v "$v" 2>$null | Out-String)
            if ($line -match 'REG_SZ') {
                $val = ($line -split '\s+')[3]
                foreach ($id in $LayoutId) {
                    if ($val -ieq $id) { reg delete $pre2 /v "$v" /f 2>&1 | Out-Null; Log "  模板删除 $v=$val" }
                }
            }
        }
        try {
            $h = $users.OpenSubKey('KLCleanTmp', $true)
            $kk = $h.OpenSubKey('Control Panel\International\User Profile', $true)
            if ($kk) {
                $langs = @($kk.GetValue('Languages')); $new = @()
                foreach ($l in $langs) {
                    $drop = $false
                    foreach ($p in $prefixes) { if ($l -ieq $p -or $l -like "$p-*") { $drop = $true } }
                    if (-not $drop) { $new += $l }
                }
                $kk.SetValue('Languages', [string[]]$new, [Microsoft.Win32.RegistryValueKind]::MultiString)
                $kk.Close()
            }
            foreach ($p in $prefixes) { try { $h.DeleteSubKeyTree("Control Panel\International\User Profile\$p", $false) } catch { } }
            $h.Close()
        } catch { }
        [gc]::Collect(); Start-Sleep -Milliseconds 500
        reg unload 'HKU\KLCleanTmp' 2>&1 | Out-Null
        Log '  模板已清理'
    } else { Log '  模板加载失败，跳过' }
}

# ---------- 4) 守卫 ----------
if ($InstallGuard) {
    Log '== 安装守卫任务 =='
    $ig = Join-Path $root 'Install-Guard.ps1'
    & $ig -LayoutId $LayoutId -LangPrefix $prefixes 2>&1 | ForEach-Object { Log ('  ' + $_) }
}

Log ''
Log '完成。请重启后打开「键盘布局」弹窗确认。'
Log ('备份目录: ' + $bak)
