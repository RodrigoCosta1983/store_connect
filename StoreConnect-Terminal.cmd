@echo off
setlocal
set "PATH=C:\Users\rodri\develop\flutter_3.32.6\bin;%PATH%"
set "FLUTTER_ROOT=C:\Users\rodri\develop\flutter_3.32.6"
powershell.exe -NoLogo -NoExit -File "%~dp0tools\Enter-StoreConnect.ps1"
endlocal
