@echo off
title Build CanteenGo Windows Installer
echo ==========================================
echo Starting CanteenGo Windows Build & Installer Process...
echo ==========================================

cd /d "%~dp0"

echo [1/4] Cleaning previous build...
call flutter clean

echo [2/4] Getting Flutter dependencies...
call flutter pub get

echo [3/4] Building Windows Release app...
call flutter build windows --release
if %errorlevel% neq 0 (
    echo [ERROR] Flutter Windows build failed!
    pause
    exit /b %errorlevel%
)

echo [4/4] Creating Professional Setup Installer using Inno Setup...
if exist "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" (
    "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" canteengo_setup.iss
) else if exist "C:\Program Files\Inno Setup 6\ISCC.exe" (
    "C:\Program Files\Inno Setup 6\ISCC.exe" canteengo_setup.iss
) else (
    echo [WARNING] Inno Setup (ISCC.exe) not found in default paths.
    echo Release files are ready at: build\windows\x64\runner\Release\
    goto finished
)

echo ==========================================
echo [SUCCESS] CanteenGo Installer ready at:
echo build\installer\CanteenGo_Setup_v1.0.0.exe
echo ==========================================

:finished
pause
