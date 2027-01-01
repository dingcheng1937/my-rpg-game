@echo off
setlocal
set "APPDATA=%~dp0Save"
set "TEMP=%APPDATA%\Temp"
set "TMP=%TEMP%"
if not exist "%TEMP%\" mkdir "%TEMP%"
if not exist "%TEMP%\" (
    echo Please extract this folder to a writable drive.
    pause
    exit /b 1
)
start "" /d "%~dp0" "%~dp0EmberHuntSquad-683d.exe" %*
