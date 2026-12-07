@echo off
setlocal
title KALLAH POS - Windows Publish to R2
echo Building and publishing Windows for the current POS release branch.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build_Windows_R2.ps1" -PublishToR2
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" echo Windows publish failed with exit code %EXIT_CODE%.
echo.
pause
exit /b %EXIT_CODE%
