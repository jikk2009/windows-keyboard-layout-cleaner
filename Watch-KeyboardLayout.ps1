<#
.SYNOPSIS
  会话级监视：把已经在当前会话里“挂着”、但在设置里删不掉的键盘布局卸掉。
  这是「弹窗里能看到、设置里没有」的最后一环：弹窗看的是会话已加载的布局，不是注册表。

.USAGE
  直接双击运行即可（普通用户权限，不需要管理员）。想开机自启就把它加到 HKCU\...\Run。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -WindowStyle Hidden -File .\Watch-KeyboardLayout.ps1 -LayoutId 0000041c
#>
param(
    [string]$LayoutId = '0000041c',
    [int]$IntervalMs = 1500
)

Add-Type -Namespace KLC -Name Native -MemberDefinition @'
[DllImport("user32.dll")] public static extern int GetKeyboardLayoutList(int n, System.IntPtr[] list);
[DllImport("user32.dll", SetLastError=true)] public static extern bool UnloadKeyboardLayout(IntPtr hkl);
'@

$target = [IntPtr]([Convert]::ToInt64($LayoutId, 16))
$logDir = Join-Path $env:LOCALAPPDATA 'KeyboardLayoutCleaner'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$log = Join-Path $logDir 'watch.log'

Write-Host "监视中：$LayoutId（每 $IntervalMs ms 检查一次，Ctrl+C 退出）"
while ($true) {
    $n = [KLC.Native]::GetKeyboardLayoutList(0, $null)
    if ($n -gt 0) {
        $arr = New-Object System.IntPtr[] $n
        [void][KLC.Native]::GetKeyboardLayoutList($n, $arr)
        foreach ($h in $arr) {
            if ($h -eq $target) {
                $ok = [KLC.Native]::UnloadKeyboardLayout($h)
                Add-Content -Path $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + "  unload=$ok") -Encoding utf8
                Write-Host ((Get-Date -Format 'HH:mm:ss') + " 已卸载 $LayoutId (ok=$ok)")
            }
        }
    }
    Start-Sleep -Milliseconds $IntervalMs
}
