@echo off
setlocal
set "BASE_DIR=%~dp0"
setlocal enabledelayedexpansion
cd /d "!BASE_DIR!"

echo [1/3] Mendeteksi IP jaringan...
echo.

set "IP_COUNT=0"
set "ADAPTER_NAME="

:: Run ipconfig, read line by line
for /f "tokens=1* delims=:" %%a in ('ipconfig') do (
    set "HEADER=%%a"
    set "VALUE=%%b"

    if defined HEADER (
        set "HEADER_CLEAN=!HEADER:"=!"

        :: Line containing "adapter" is an adapter section header
        if not "!HEADER_CLEAN:adapter=!"=="!HEADER_CLEAN!" (
            set "ADAPTER_NAME=!HEADER_CLEAN!"
            for /f "tokens=*" %%x in ("!ADAPTER_NAME!") do set "ADAPTER_NAME=%%x"
        )

        :: Line with IPv4 Address
        if not "!HEADER_CLEAN:IPv4=!"=="!HEADER_CLEAN!" (
            if defined VALUE (
                set "IP_VAL=!VALUE!"
                :: Strip leading spaces and preferred/deprecated flags if present
                for /f "tokens=1 delims=( " %%i in ("!IP_VAL!") do set "IP_VAL=%%i"

                if not "!IP_VAL!"=="" (
                    set /a "IP_COUNT+=1"
                    set "IP_!IP_COUNT!=!IP_VAL!"
                    set "DESC_!IP_COUNT!=!ADAPTER_NAME!"
                )
            )
        )
    )
)

if !IP_COUNT! equ 0 (
    echo Tidak ada adapter jaringan yang terdeteksi. Program berhenti.
    pause
    exit /b 1
)

echo Adapter jaringan yang terdeteksi:
echo.

for /l %%i in (1,1,!IP_COUNT!) do (
    echo   %%i. !IP_%%i! ^(!DESC_%%i!^)
)

echo.
set "CHOICE="
set /p "CHOICE=Pilih adapter jaringan (1-!IP_COUNT!): "
if not defined CHOICE set "CHOICE=1"

:: Validate choice (digits only and defined index)
set "BAD_CHOICE="
for /f "delims=0123456789" %%z in ("!CHOICE!") do set "BAD_CHOICE=1"
if defined BAD_CHOICE (
    echo Pilihan tidak valid. Program berhenti.
    pause
    exit /b 1
)
if not defined IP_!CHOICE! (
    echo Pilihan tidak valid. Program berhenti.
    pause
    exit /b 1
)

for %%c in (!CHOICE!) do (
    set "SELECTED_IP=!IP_%%c!"
    set "SELECTED_DESC=!DESC_%%c!"
)

echo.
echo IP yang dipilih: !SELECTED_IP! ^(!SELECTED_DESC!^)
echo.

echo [2/3] Memeriksa sertifikat SSL untuk IP !SELECTED_IP!...
if exist "!BASE_DIR!BUAT-SERTIFIKAT.bat" (
    call "!BASE_DIR!BUAT-SERTIFIKAT.bat" --ip "!SELECTED_IP!" --auto --if-needed
    if errorlevel 1 (
        echo.
        echo Gagal membuat atau memverifikasi sertifikat SSL. Program berhenti.
        pause
        exit /b 1
    )
) else (
    if not exist "!BASE_DIR!certs\server.crt" (
        echo Sertifikat tidak ditemukan dan BUAT-SERTIFIKAT.bat tidak tersedia.
        pause
        exit /b 1
    )
)
echo.
echo [3/3] Menjalankan server VDO.Ninja...

set "PORT=8443"
set "WEB_ROOT=!BASE_DIR!site"
set "CERT_PATH=!BASE_DIR!certs\server.crt"
set "KEY_PATH=!BASE_DIR!certs\server.key"
set "UV_THREADPOOL_SIZE=2"

echo ========================================================
echo  VDO.Ninja Offline Server (SALIN URL DI BROWSER ANDA)
echo  Akses dari PC ini: https://!SELECTED_IP!:%PORT%
echo  Akses dari HP/kamera lain: https://!SELECTED_IP!:%PORT%
echo ========================================================

node server.js
pause
