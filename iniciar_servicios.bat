@echo off
setlocal
title DyslexiaApp - Servicios
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0v2.0\scripts\start-services.ps1" %*
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" (
  echo.
  echo No se pudieron iniciar todos los servicios. Revisa el mensaje anterior.
  pause
)
exit /b %RESULT%
