@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0service.ps1" -Action Uninstall
set "RESULT=%ERRORLEVEL%"
pause
exit /b %RESULT%
