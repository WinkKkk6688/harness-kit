@echo off
chcp 65001 >nul
title Harness Kit 控制台
cd /d "%~dp0"
echo Starting Harness Kit Console...
start "" http://127.0.0.1:{{CONSOLE_PORT}}/
node server.js
pause
