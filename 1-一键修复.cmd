@echo off
chcp 65001 >nul
title Win11 多余输入法 - 一键修复
cd /d "%~dp0"

net session >nul 2>&1
if errorlevel 1 (
  echo 正在请求管理员权限，请在弹出的窗口点“是”...
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)

echo ==========================================
echo   Win11 多余键盘布局 / 输入法  一键修复
echo ==========================================
echo.
echo [1/2] 清理注册表里的残留布局（会自动备份）...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Clean-KeyboardLayout.ps1" -InstallGuard
echo.
echo [2/2] 安装会话监视器（开机自动运行，不弹窗）...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-Watcher.ps1"
echo.
echo ==========================================
echo   完成！请重启一次电脑，然后打开
echo   Win+空格 那个“键盘布局”弹窗检查。
echo ==========================================
pause
