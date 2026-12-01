@echo off
rem Starts the TaskFlow backend (Django, port 8000) and frontend (port 8080),
rem then opens the app in the browser. Close the two server windows to stop.
rem Running it again first stops the TaskFlow servers that are already open,
rem so there is only ever one copy of each.
cd /d "%~dp0"

if not exist "backend\.venv\Scripts\python.exe" (
  echo backend\.venv not found. See README.md for backend setup.
  pause
  exit /b 1
)
if not exist "frontend\build\web\index.html" (
  echo frontend\build\web not found. Run "flutter build web" in the frontend folder first.
  pause
  exit /b 1
)

echo Stopping any TaskFlow servers that are already running...
taskkill /FI "WINDOWTITLE eq TaskFlow backend*" /T /F >nul 2>&1
taskkill /FI "WINDOWTITLE eq TaskFlow frontend*" /T /F >nul 2>&1
powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='python.exe'\" | Where-Object { $_.CommandLine -match 'manage\.py runserver 127\.0\.0\.1:8000|http\.server 8080|serve_frontend\.py' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
timeout /t 1 /nobreak >nul

start "TaskFlow backend" cmd /k "backend\.venv\Scripts\python.exe backend\manage.py runserver 127.0.0.1:8000"
start "TaskFlow frontend" cmd /k "backend\.venv\Scripts\python.exe serve_frontend.py 8080"

timeout /t 4 /nobreak >nul
start "" http://localhost:8080
