@echo off
setlocal
set "RCLONE=C:\Tools\rclone\rclone.exe"
set "CONFIG=%APPDATA%\rclone\rclone.conf"
set "LOG=C:\Tools\rclone\rclone.log"
title KALLAH R2 Drive

if not exist "%RCLONE%" (
    echo ERROR: rclone.exe not found.
    goto failed
)
if not exist "%CONFIG%" (
    echo ERROR: Existing Rclone configuration not found.
    goto failed
)

powershell.exe -NoProfile -Command "if (Test-Path -LiteralPath 'R:\') { exit 0 }; exit 1"
if not errorlevel 1 (
    echo R: is already accessible. No new mount started.
    explorer.exe R:\
    exit /b 0
)

rem Check whether the same mount is already starting.
powershell.exe -NoProfile -Command "$p = Get-CimInstance Win32_Process -Filter 'Name = ''rclone.exe''' -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match '\bmount\s+r2:kallah\s+R:' }; if ($p) { exit 0 }; exit 1"
if not errorlevel 1 goto waitmount

echo Connecting KALLAH R2 to R: ...
start "" "%RCLONE%" mount r2:kallah R: --config "%CONFIG%" --vfs-cache-mode writes --vfs-write-back 5s --volname "KALLAH R2" --no-console --log-file "%LOG%" --log-level INFO

:waitmount
powershell.exe -NoProfile -Command "for ($i=0; $i -lt 30; $i++) { if (Test-Path -LiteralPath 'R:\') { exit 0 }; Start-Sleep -Seconds 1 }; exit 1"
if errorlevel 1 (
    echo ERROR: R: did not become accessible within 30 seconds.
    echo Check your internet connection and the log below.
    if exist "%LOG%" powershell.exe -NoProfile -Command "Get-Content -LiteralPath $env:LOG -Tail 15"
    goto failed
)

echo R: is connected.
explorer.exe R:\
exit /b 0

:failed
echo.
pause
exit /b 1
