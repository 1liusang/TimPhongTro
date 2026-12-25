@echo off
setlocal
cd /d "%~dp0" || exit /b 1
docker compose stop cron dashboard backend
if errorlevel 1 (
    echo Khong dung duoc may chu. Kiem tra Docker Desktop.
    pause
    exit /b 1
)
exit /b 0
