@echo off
setlocal
cd /d "%~dp0" || exit /b 1

docker info --format "{{.ServerVersion}}" >nul 2>&1
if errorlevel 1 (
    echo Dang mo Docker Desktop...
    docker desktop start --timeout 90 || goto :failed
)

echo Dang khoi dong may chu Tro Tot...
docker compose up -d --build --quiet-build --wait --wait-timeout 180 || goto :failed
echo Tro Tot dang chay tai http://127.0.0.1:8765/health
for /f "delims=" %%p in ('docker compose port dashboard 8080') do echo Dashboard: http://%%p
echo Tu dong nhap tin Cho Tot sau moi 5 gio. Xem ket qua bang docker compose logs --tail 20 cron

set "ADB=adb.exe"
if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if exist "%ANDROID_SDK_ROOT%\platform-tools\adb.exe" set "ADB=%ANDROID_SDK_ROOT%\platform-tools\adb.exe"
if exist "%ANDROID_HOME%\platform-tools\adb.exe" set "ADB=%ANDROID_HOME%\platform-tools\adb.exe"
"%ADB%" -e get-state >nul 2>&1 || goto :offline
"%ADB%" -e reverse tcp:8765 tcp:8765 || goto :offline
echo Da ket noi may ao Android.
exit /b 0

:offline
echo May chu da san sang. Mo mot may ao Android roi chay lai tep nay de ket noi.
exit /b 0

:failed
echo Khong khoi dong duoc may chu. Kiem tra Docker Desktop, cong 8765 va cong dashboard.
pause
exit /b 1
