@echo off
rem Super Mario Galaxy launcher - double-click this.
rem Runs Launch.ps1 next to it: a settings window, then the game with those settings.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch.ps1" %*
if errorlevel 1 pause
