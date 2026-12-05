@echo off
rem Copyright (c) 2026 Daniel Handika
rem SPDX-License-Identifier: MIT
rem Licensed under the MIT License (see docs/LICENSE-MIT).
rem Note: When distributed as part of this repository, the combined work is governed by GNU AGPL-3.0-only (see LICENSE).
setlocal
set "BASE_DIR=%~dp0"
setlocal enabledelayedexpansion
cd /d "!BASE_DIR!"

echo [1/4] Memeriksa dependensi Node.js (node_modules)...
where node >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Node.js tidak ditemukan di PC ini.
    echo Silakan install Node.js LTS terlebih dahulu dari: https://nodejs.org/
    pause
    exit /b 1
)
where npm >nul 2>&1
if errorlevel 1 (
    echo [ERROR] npm tidak ditemukan di PC ini.
    echo Pastikan Node.js beserta npm sudah terinstall dengan benar.
    pause
    exit /b 1
)

set "NEED_NPM_INSTALL=0"
if not exist "!BASE_DIR!node_modules\express\package.json" set "NEED_NPM_INSTALL=1"
if not exist "!BASE_DIR!node_modules\ws\package.json" set "NEED_NPM_INSTALL=1"
if not exist "!BASE_DIR!node_modules\cors\package.json" set "NEED_NPM_INSTALL=1"

if "!NEED_NPM_INSTALL!"=="1" (
    echo [INFO] Folder node_modules belum lengkap. Menjalankan "npm install" secara otomatis...
    echo        Mohon tunggu, pastikan PC terhubung ke internet untuk instalasi pertama kali.
    echo.
    call npm install --no-audit --no-fund
    if errorlevel 1 (
        echo.
        echo [ERROR] Gagal menjalankan "npm install".
        echo         Pastikan koneksi internet aktif lalu jalankan ulang MULAI-SERVER.bat.
        pause
        exit /b 1
    )
    echo.
    echo [OK] Instalasi node_modules berhasil.
) else (
    echo [OK] Dependensi node_modules sudah siap.
)
echo.

echo [2/4] Mendeteksi IP jaringan...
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

echo [3/4] Memeriksa sertifikat SSL untuk IP !SELECTED_IP!...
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
echo [4/4] Menjalankan server VDO.Ninja...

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
