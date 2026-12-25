@echo off
setlocal
cd /d "%~dp0" || exit /b 1
chcp 65001 >nul
if not "%~1"=="" goto :args
echo.
echo NHAP PHONG TU NHA TOT
echo.
echo 1. Xem truoc danh sach Da Lat
echo 2. Nhap phong Da Lat vao hang cho duyet
echo 3. Nhap va duyet ngay tin moi o Da Lat
echo 4. Xem truoc danh sach toan quoc
echo 5. Nhap phong toan quoc vao hang cho duyet
echo 6. Nhap va duyet ngay tin moi tren toan quoc
echo 0. Thoat
choice /C 1234560 /N /M "Chon thao tac [1-6, 0]: "
if errorlevel 7 exit /b 0
if errorlevel 6 (set "OPTS=--publish"& goto :run)
if errorlevel 5 (set "OPTS="& goto :run)
if errorlevel 4 (set "OPTS=--dry-run"& goto :run)
if errorlevel 3 (set "OPTS=--dalat --publish"& goto :run)
if errorlevel 2 (set "OPTS=--dalat"& goto :run)
if errorlevel 1 (set "OPTS=--dalat --dry-run"& goto :run)
exit /b 1
:run
call Chay-may-chu.cmd || exit /b 1
docker compose exec -T backend python import_nhatot.py %OPTS%
set "RESULT=%ERRORLEVEL%"
echo.
echo Keo xuong de tai lai trang chu trong app. Co the doi ban kinh tim phong.
pause
exit /b %RESULT%
:args
call Chay-may-chu.cmd || exit /b 1
docker compose exec -T backend python import_nhatot.py %*
exit /b %ERRORLEVEL%
