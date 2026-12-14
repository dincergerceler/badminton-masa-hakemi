@echo off
chcp 65001 >nul
echo ========================================================
echo   BADMINTON MASA HAKEMI (FLUTTER) - WINDOWS SETUP
echo ========================================================
echo.

if not exist "windows" (
    echo [1/4] Platform klasorleri olusturuluyor (Windows, Android, iOS)...
    call flutter create --platforms=windows,android,ios .
)

echo [2/4] Paketler indiriliyor...
call flutter pub get

echo [3/4] Windows Release (.exe) derleniyor...
call flutter build windows --release
if errorlevel 1 (
    echo HATA: Derleme basarisiz oldu. Visual Studio C++ araclarinin kurulu oldugundan emin olun.
    pause
    exit /b 1
)

if exist "web_spectator" (
    xcopy /E /I /Y "web_spectator" "build\windows\x64\runner\Release\web_spectator" >nul
)

echo [4/4] Inno Setup ile Kurulum Dosyasi olusturuluyor...
set ISCC="C:\Program Files (x86)\Inno Setup 6\ISCC.exe"
if exist %ISCC% (
    %ISCC% installer_flutter.iss
    echo.
    echo BASARILI! Kurulum dosyasi: Output\BadmintonMasaHakemi_Kurulum_v2.exe
) else (
    echo UYARI: Inno Setup 6 bulunamadi. Sadece .exe uretildi:
    echo build\windows\x64\runner\Release\badminton_masa_hakemi.exe
)
pause
