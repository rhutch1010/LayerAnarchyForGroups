@echo off
setlocal EnableDelayedExpansion

REM Optional: Set your exact WoW Forever AddOns path here to override auto-detection
set "CUSTOM_ADDONS_DIR="

set "ADDONS_DIR="
if not "%~1"=="" set "ADDONS_DIR=%~1"
if not defined ADDONS_DIR if defined WOW_FOREVER_ADDONS set "ADDONS_DIR=%WOW_FOREVER_ADDONS%"
if not defined ADDONS_DIR if defined CUSTOM_ADDONS_DIR set "ADDONS_DIR=%CUSTOM_ADDONS_DIR%"

if not defined ADDONS_DIR (
    for %%D in (
        "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns"
        "C:\Program Files\World of Warcraft\_forever_\Interface\AddOns"
        "D:\World of Warcraft\_forever_\Interface\AddOns"
        "D:\Games\World of Warcraft\_forever_\Interface\AddOns"
        "E:\World of Warcraft\_forever_\Interface\AddOns"
        "E:\Games\World of Warcraft\_forever_\Interface\AddOns"
        "C:\Games\World of Warcraft\_forever_\Interface\AddOns"
    ) do (
        if not defined ADDONS_DIR if exist "%%~D" set "ADDONS_DIR=%%~D"
    )
)

if not defined ADDONS_DIR (
    echo [ERROR] Could not auto-detect your WoW Forever Interface\AddOns folder.
    echo.
    echo Edit deploy.bat and set CUSTOM_ADDONS_DIR at the top, or pass the path:
    echo   deploy.bat "D:\Path\To\World of Warcraft\_forever_\Interface\AddOns"
    echo.
    pause
    exit /b 1
)

echo Deploying LayerAnarchyGroups to:
echo   %ADDONS_DIR%\LayerAnarchyGroups
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\package.ps1" -Version 0.2.1 -DeployPath "%ADDONS_DIR%"
if errorlevel 1 (
    echo.
    echo [ERROR] Deployment failed.
    pause
    exit /b 1
)

echo.
echo Deployment complete! Run /reload in WoW Forever (or restart WoW if this is the first install).
echo.
if /I not "%~2"=="--nopause" pause
endlocal
