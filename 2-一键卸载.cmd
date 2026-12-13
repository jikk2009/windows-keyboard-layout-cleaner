@echo off
chcp 65001 >nul
title Win11 多余输入法 - 一键卸载
cd /d "%~dp0"

net session >nul 2>&1
if errorlevel 1 (
  echo 正在请求管理员权限，请在弹出的窗口点“是”...
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)

echo ==========================================
echo   卸载：删除守卫任务、自启项和监视进程
echo ==========================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Uninstall.ps1"
echo.
echo 如需恢复注册表，请导入 backup 文件夹里最近一次的 .reg 文件。
pause
