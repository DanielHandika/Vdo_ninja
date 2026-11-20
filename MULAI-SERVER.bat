@echo off
cd /d "%~dp0"
setlocal enabledelayedexpansion

echo [1/3] Mendeteksi IP jaringan...
echo.

set "IP_COUNT=0"
set "ADAPTER_NAME="

:: Run ipconfig, read line by line
for /f "tokens=1* delims=:" %%a in ('ipconfig') do (
    set "HEADER=%%a"
    set "VALUE=%%b"

    :: Line ending with "adapter ..." is an adapter section header
    echo !HEADER! | findstr /i "adapter" >nul
    if !errorlevel! equ 0 (
        set "ADAPTER_NAME=!HEADER!"
        :: Clean leading spaces or text if any
        for /f "tokens=*" %%x in ("!ADAPTER_NAME!") do set "ADAPTER_NAME=%%x"
    )

    :: Line with IPv4 Address
    echo !HEADER! | findstr /i "IPv4" >nul
    if !errorlevel! equ 0 (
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

if %IP_COUNT% equ 0 (
    echo Tidak ada adapter jaringan yang terdeteksi. Program berhenti.
    pause
    exit /b 1
)

echo Adapter jaringan yang terdeteksi:
echo.

for /l %%i in (1,1,%IP_COUNT%) do (
    echo   %%i. !IP_%%i! (!DESC_%%i!)
)

echo.
set /p "CHOICE=Pilih adapter jaringan (1-%IP_COUNT%): "
if "%CHOICE%"=="" set "CHOICE=1"

:: Validate choice
if not defined IP_%CHOICE% (
    echo Pilihan tidak valid. Program berhenti.
    pause
    exit /b 1
)

set "SELECTED_IP=!IP_%CHOICE%!"
set "SELECTED_DESC=!DESC_%CHOICE%!"

echo.
echo IP yang dipilih: %SELECTED_IP% (%SELECTED_DESC%)
echo.

set "PORT=8443"
set "WEB_ROOT=%~dp0site"
set "CERT_PATH=%~dp0certs\server.crt"
set "KEY_PATH=%~dp0certs\server.key"
set "UV_THREADPOOL_SIZE=2"

echo ========================================================
echo  VDO.Ninja Offline Server (SALIN URL DI BROWSER ANDA)
echo  Akses dari PC ini: https://%SELECTED_IP%:%PORT%
echo  Akses dari HP/kamera lain: https://%SELECTED_IP%:%PORT%
echo ========================================================

node server.js
pause