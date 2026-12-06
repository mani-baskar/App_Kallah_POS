@echo off
setlocal
title KALLAH POS - Windows Publish to R2
echo =========================================================
echo   KALLAH POS - Windows Release Build + Direct R2 Publish
echo =========================================================
echo.
echo   Select Target Environment:
echo     [1] DEV  -^> R:\kallah-dev\app-updates\kallah-pos\windows
echo     [2] TST  -^> R:\kallah-tst\app-updates\kallah-pos\windows
echo     [3] PRD  -^> R:\kallah\app-updates\kallah-pos\windows
echo     [0] Cancel
echo.

choice /c 1230 /n /m "Enter choice [1/2/3/0]: "
if errorlevel 4 (
    echo Cancelled.
    exit /b 0
)
if errorlevel 3 (
    set "TARGET_ENV=prd"
    set "TARGET_DIR=R:\kallah\app-updates\kallah-pos\windows"
    goto :run
)
if errorlevel 2 (
    set "TARGET_ENV=tst"
    set "TARGET_DIR=R:\kallah-tst\app-updates\kallah-pos\windows"
    goto :run
)
if errorlevel 1 (
    set "TARGET_ENV=dev"
    set "TARGET_DIR=R:\kallah-dev\app-updates\kallah-pos\windows"
    goto :run
)

:run
echo.
echo Selected: %TARGET_ENV% ^(%TARGET_DIR%^)
echo.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build_Windows_R2.ps1" -Environment %TARGET_ENV% -R2WindowsDir "%TARGET_DIR%" -PublishToR2
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if "%EXIT_CODE%"=="0" (
    echo Windows publish ^(%TARGET_ENV%^) completed successfully.
) else (
    echo Windows publish ^(%TARGET_ENV%^) failed with exit code %EXIT_CODE%.
)

echo.
pause
exit /b %EXIT_CODE%
