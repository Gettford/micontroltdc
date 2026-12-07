@echo off
title MiControl TDC - Servidor Local
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"
pause
