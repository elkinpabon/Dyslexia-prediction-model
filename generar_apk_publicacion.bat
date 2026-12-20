@echo off
setlocal
title DyslexiaApp - Generar APK para publicar
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0v2.0\scripts\generar-apk-publicacion.ps1" %*
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" (
  echo.
  echo No se pudo generar el APK. Revisa el mensaje anterior.
  pause
)
exit /b %RESULT%
