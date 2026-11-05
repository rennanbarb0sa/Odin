@echo off
rem Abre o Odin (pede permissao de administrador)
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0Odin.ps1"
