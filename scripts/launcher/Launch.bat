@echo off
rem Super Mario Galaxy launcher - double-click this.
rem Opens the window with Play and simple settings (the same as Play.bat).
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0Launch.ps1" %*
