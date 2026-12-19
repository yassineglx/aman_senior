@echo off
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Node.js ^>= 18 is required. Install from https://nodejs.org
    pause
    exit /b 1
)
node scripts\start-aman.mjs %*
if errorlevel 1 pause
