@echo off
rem start-windows.bat: starts ooPaint in your browser. Leave this window open while you paint.
rem Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve.ps1"
if errorlevel 1 pause
