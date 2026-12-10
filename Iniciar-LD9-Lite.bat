@echo off
title LD9 Lite
cd /d "%~dp0"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0src\LD9Lite.ps1"
if errorlevel 1 pause
