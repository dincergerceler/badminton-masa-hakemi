@echo off
chcp 65001 >nul
powershell -NoProfile -Command "foreach ($f in Get-ChildItem -Path '%~dp0lib' -Recurse -Filter '*.dart') { $f.LastWriteTime = Get-Date }"
echo.
echo ========================================================
echo   TAMAMLANDI! Tum dosyalarin tarihi guncellendi.
echo   Simdi acik olan siyah CMD penceresine tiklayip
echo   klavyeden buyuk R tusuna basin.
echo ========================================================
timeout /t 2 >nul
