@echo off
setlocal
chcp 65001 >nul
pushd "%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Root-BTK.ps1" -ActivateOnly %*
echo.
pause
popd
