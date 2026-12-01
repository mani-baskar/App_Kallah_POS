@echo off
setlocal
title KALLAH POS - Android Publish to R2
echo =========================================================
echo   KALLAH POS - Android Release Build + Direct R2 Publish
echo   Target: R:\app-updates\kallah-pos\android
echo =========================================================
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build_Android_R2.ps1" -Target Phone -PublishToR2
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if "%EXIT_CODE%"=="0" (
    echo [OK] Android build and R2 publish completed successfully.
) else (
    echo [FAILED] Android publish exited with code %EXIT_CODE%.
)
echo.
pause
exit /b %EXIT_CODE%
