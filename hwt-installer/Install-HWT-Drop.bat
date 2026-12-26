@echo off
setlocal
chcp 65001 >nul
pushd "%~dp0"
set "PSEXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if "%~1"=="" (
  echo Drag one or more .hwt files onto this BAT file.
  pause
  exit /b 1
)
:next
if "%~1"=="" goto done
"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-HWT.ps1" -Cli -Files "%~1"
shift
goto next
:done
echo.
pause
popd
