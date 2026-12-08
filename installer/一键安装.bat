# 一键安装.bat — 换电脑时装好整套 Harness Kit
@echo off
chcp 65001 >nul
title Harness Kit 一键安装器
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0一键安装.ps1"
pause
