@echo off
setlocal
title KALLAH POS - Windows Publish to R2
echo =========================================================
echo   KALLAH POS - Windows Release Build + Direct R2 Publish
echo   Target: R:\app-updates\kallah-pos\windows
echo =========================================================
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build_Windows_R2.ps1" -PublishToR2
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if "%EXIT_CODE%"=="0" (
    echo [OK] Windows build and R2 publish completed successfully.
) else (
    echo [FAILED] Windows publish exited with code %EXIT_CODE%.
)
echo.
pause
exit /b %EXIT_CODE%
