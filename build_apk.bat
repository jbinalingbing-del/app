@echo off
echo Oug build Android APK for mobile phone!
cd /d "%~dp0"

echo Clean old build...
call flutter clean

echo Get dependencies...
call flutter pub get

echo Build Android APK Release...
call flutter build apk --release

echo ==========================================
echo Oug done! Mobile APK ready at:
echo build\app\outputs\flutter-apk\app-release.apk
echo ==========================================
pause
