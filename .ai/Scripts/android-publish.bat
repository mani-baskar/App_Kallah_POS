@echo off
setlocal
title KALLAH POS - Android Publish to R2
if not "%~2"=="" exit /b 2
if /i "%~1"=="--check" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build_Android_R2.ps1" -PublishToR2 -CheckOnly
    goto :done
)
if not "%~1"=="" exit /b 2
echo Building and publishing Android for the current POS release branch.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build_Android_R2.ps1" -PublishToR2
:done
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" echo Android publish failed with exit code %EXIT_CODE%.
echo.
if /i not "%~1"=="--check" pause
exit /b %EXIT_CODE%
