@echo off
rem Abre o ROdin sem o ROdin.exe (pede permissao de administrador)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0Odin.ps1"
