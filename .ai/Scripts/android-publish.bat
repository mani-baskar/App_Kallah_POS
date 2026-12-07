@echo off
setlocal
title KALLAH POS - Android Publish to R2
echo Building and publishing Android for the current POS release branch.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build_Android_R2.ps1" -Target Phone -PublishToR2
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" echo Android publish failed with exit code %EXIT_CODE%.
echo.
pause
exit /b %EXIT_CODE%
