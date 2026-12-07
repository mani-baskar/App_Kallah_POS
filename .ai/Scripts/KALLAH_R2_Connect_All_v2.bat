@echo off
setlocal EnableExtensions DisableDelayedExpansion
title KALLAH R2 - DEV / TST / PRD - v2
set "RCLONE=C:\Tools\rclone\rclone.exe"
set "CFG=%APPDATA%\rclone\rclone.conf"
set "LOG=C:\Tools\rclone\rclone-combined.log"
if not exist "%RCLONE%" (
    echo ERROR: Rclone executable not found.
    goto fail
)
if not exist "%CFG%" (
    echo ERROR: Config file not found at:
    echo "%CFG%"
    echo Run this BAT under the same Windows account as your working PowerShell.
    "%RCLONE%" config file
    goto fail
)
if exist "R:\" (
    if exist "R:\kallah-dev\" if exist "R:\kallah-tst\" if exist "R:\kallah\" goto success
    echo ERROR: R: is already occupied by another drive or mount.
    echo Safely close the existing mount after pending uploads finish.
    goto fail
)
echo Using existing configuration: "%CFG%"
echo Checking bucket permissions directly - no account-wide listing needed.
set "FAILED="
for %%B in (kallah kallah-dev kallah-tst) do (
    echo Checking %%B ...
    "%RCLONE%" --config "%CFG%" lsf r2:%%B --s3-no-check-bucket --max-depth 1 --retries 1 --low-level-retries 1 --contimeout 10s --timeout 20s >nul
    if errorlevel 1 (
        echo FAILED: %%B
        set "FAILED=1"
    ) else (
        echo OK: %%B
    )
)
if defined FAILED (
    echo.
    echo ERROR: At least one bucket could not be accessed.
    echo For HTTP 403, check R2 Object Read and Write token permissions.
    echo No mount started and no cloud objects were changed.
    goto fail
)
rem Temporary remote. No changes to rclone.conf.
set "RCLONE_CONFIG_KALLAH_ALL_TYPE=combine"
set "RCLONE_CONFIG_KALLAH_ALL_UPSTREAMS=kallah-dev=r2:kallah-dev kallah-tst=r2:kallah-tst kallah=r2:kallah"
echo Mounting R: ...
start "" "%RCLONE%" --config "%CFG%" mount kallah_all: R: --s3-no-check-bucket --vfs-cache-mode writes --vfs-write-back 5s --volname "KALLAH R2" --no-console --log-file "%LOG%" --log-level INFO
for /l %%I in (1,1,45) do (
    if exist "R:\kallah-dev\" if exist "R:\kallah-tst\" if exist "R:\kallah\" goto success
    timeout /t 1 /nobreak >nul
)
echo ERROR: Combined drive not confirmed. Log: "%LOG%"
if exist "%LOG%" powershell.exe -NoProfile -Command "Get-Content -LiteralPath $env:LOG -Tail 20"
goto fail
:success
echo R: is connected with all three buckets.
explorer.exe R:\
exit /b 0
:fail
echo.
echo Press any key to close.
pause >nul
exit /b 1
