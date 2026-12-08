# 同步.bat — 双远端同步菜单（供人双击用）
@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo ============================================
echo   Harness 同步工具
echo   1 = 拉取（开工）   2 = 推送（收尾）
echo ============================================
set /p op=请输入 1 或 2:
if "%op%"=="1" powershell -NoProfile -ExecutionPolicy Bypass -File sync.ps1 -PullOnly
if "%op%"=="2" (
  set /p msg=提交说明:
  powershell -NoProfile -ExecutionPolicy Bypass -File sync.ps1 %msg%
)
pause
