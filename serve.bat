@echo off
title SmartQR Queue Display
cd /d "%~dp0build\web"
where python >nul 2>nul
if %errorlevel% neq 0 (
  echo.
  echo Python is required to serve this page.
  echo Install it from https://www.python.org/downloads/
  echo and tick "Add python.exe to PATH" during setup.
  echo.
  pause
  exit /b 1
)
echo SmartQR Queue Display: http://localhost:8080
start "" http://localhost:8080
python -m http.server 8080
