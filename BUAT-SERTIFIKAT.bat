@echo off
rem Copyright (c) 2026 Daniel Handika
rem SPDX-License-Identifier: MIT
rem Licensed under the MIT License (see docs/LICENSE-MIT).
rem Note: When distributed as part of this repository, the combined work is governed by GNU AGPL-3.0-only (see LICENSE).
setlocal
set "BASE_DIR=%~dp0"
set "CERT_DIR=%BASE_DIR%certs"
setlocal enabledelayedexpansion
cd /d "!BASE_DIR!"
set "MSYS_NO_PATHCONV=1"
set "MSYS2_ARG_CONV_EXCL=*"

set "OPT_IP="
set "OPT_AUTO=0"
set "OPT_IF_NEEDED=0"
set "OPT_RESET_CA=0"
set "OPT_NO_INSTALL=0"
set "CA_NEWLY_INSTALLED=0"
set "CERT_REGENERATED=0"

:parse_args
if "%~1"=="" goto args_done
set "ARG=%~1"
if /i "!ARG!"=="--help" goto show_help
if /i "!ARG!"=="-h" goto show_help
if "!ARG!"=="/?" goto show_help
if /i "!ARG!"=="--auto" (
    set "OPT_AUTO=1"
    shift
    goto parse_args
)
if /i "!ARG!"=="--if-needed" (
    set "OPT_IF_NEEDED=1"
    shift
    goto parse_args
)
if /i "!ARG!"=="--reset-ca" (
    set "OPT_RESET_CA=1"
    shift
    goto parse_args
)
if /i "!ARG!"=="--no-install" (
    set "OPT_NO_INSTALL=1"
    shift
    goto parse_args
)
if /i "!ARG!"=="--ip" (
    if "%~2"=="" (
        echo [ERROR] Opsi --ip membutuhkan nilai alamat IPv4.
        goto fail_exit
    )
    set "OPT_IP=%~2"
    shift
    shift
    goto parse_args
)
echo [ERROR] Opsi tidak dikenal: !ARG!
echo Jalankan BUAT-SERTIFIKAT.bat --help untuk melihat cara penggunaan.
goto fail_exit

:args_done
echo ========================================================
echo  VDO.Ninja Offline - Generator Sertifikat SSL Lokal
echo ========================================================
echo.

call :find_openssl
if not defined OPENSSL (
    echo [ERROR] OpenSSL tidak ditemukan di PC ini.
    echo.
    echo Cara mengatasinya:
    echo   1. Install Git for Windows ^(sudah termasuk OpenSSL^):
    echo      https://git-scm.com/download/win
    echo   2. Atau install OpenSSL for Windows dan pastikan openssl.exe ada di PATH.
    echo.
    goto fail_exit
)
echo [OK] OpenSSL ditemukan: !OPENSSL!

if defined OPT_IP (
    set "SELECTED_IP=!OPT_IP!"
    set "SELECTED_DESC=Parameter --ip"
    goto ip_ready
)

echo [INFO] Mendeteksi adapter jaringan...
set "IP_COUNT=0"
set "ADAPTER_NAME="

for /f "tokens=1* delims=:" %%a in ('ipconfig') do (
    set "HEADER=%%a"
    set "VALUE=%%b"
    if defined HEADER (
        set "HEADER_CLEAN=!HEADER:"=!"
        if not "!HEADER_CLEAN:adapter=!"=="!HEADER_CLEAN!" (
            set "ADAPTER_NAME=!HEADER_CLEAN!"
            for /f "tokens=*" %%x in ("!ADAPTER_NAME!") do set "ADAPTER_NAME=%%x"
        )
        if not "!HEADER_CLEAN:IPv4=!"=="!HEADER_CLEAN!" (
            if defined VALUE (
                set "IP_VAL=!VALUE!"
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

if "!OPT_AUTO!"=="1" goto auto_pick_ip
goto interactive_pick_ip

:auto_pick_ip
if !IP_COUNT! equ 0 (
    echo [ERROR] Tidak ada adapter jaringan IPv4 terdeteksi dan --ip tidak diberikan.
    goto fail_exit
)
set "SELECTED_IP=!IP_1!"
set "SELECTED_DESC=!DESC_1!"
goto ip_ready

:interactive_pick_ip
echo.
if !IP_COUNT! equ 0 (
    echo Tidak ada adapter jaringan IPv4 yang terdeteksi secara otomatis.
    set "SELECTED_IP="
    set /p "SELECTED_IP=Masukkan alamat IPv4 server (misal 192.168.1.50): "
    set "SELECTED_DESC=Input manual"
    goto ip_ready
)

echo Adapter jaringan yang terdeteksi:
echo.
for /l %%i in (1,1,!IP_COUNT!) do (
    echo   %%i. !IP_%%i! ^(!DESC_%%i!^)
)
echo   0. Masukkan IP secara manual
echo.
set "CHOICE="
set /p "CHOICE=Pilih adapter jaringan (1-!IP_COUNT!, atau 0 untuk input manual) [1]: "
if not defined CHOICE set "CHOICE=1"

if "!CHOICE!"=="0" (
    set "SELECTED_IP="
    set /p "SELECTED_IP=Masukkan alamat IPv4 server (misal 192.168.1.50): "
    set "SELECTED_DESC=Input manual"
    goto ip_ready
)

set "BAD_CHOICE="
for /f "delims=0123456789" %%z in ("!CHOICE!") do set "BAD_CHOICE=1"
if defined BAD_CHOICE (
    echo [ERROR] Pilihan tidak valid.
    goto fail_exit
)
if not defined IP_!CHOICE! (
    echo [ERROR] Pilihan tidak valid.
    goto fail_exit
)
for %%c in (!CHOICE!) do (
    set "SELECTED_IP=!IP_%%c!"
    set "SELECTED_DESC=!DESC_%%c!"
)

:ip_ready
set "IP_TO_CHECK=!SELECTED_IP!"
call :validate_ip
if errorlevel 1 (
    echo [ERROR] Alamat IPv4 tidak valid: "!SELECTED_IP!"
    echo Contoh format yang benar: 192.168.1.50
    goto fail_exit
)

echo [OK] IP server dipilih: !SELECTED_IP! ^(!SELECTED_DESC!^)

if not exist "!CERT_DIR!" (
    mkdir "!CERT_DIR!"
    if errorlevel 1 (
        echo [ERROR] Gagal membuat folder certs: "!CERT_DIR!"
        goto fail_exit
    )
)

if "!OPT_IF_NEEDED!"=="1" if "!OPT_RESET_CA!"=="0" (
    call :check_existing_bundle
    if not errorlevel 1 (
        echo [OK] Sertifikat SSL untuk IP !SELECTED_IP! sudah ada dan masih berlaku.
        goto install_trust_store
    )
)

:: Check existing Root CA validity (at least 30 days = 2592000 seconds)
set "CA_VALID=0"
if exist "!CERT_DIR!\rootCA.crt" if exist "!CERT_DIR!\rootCA.key" (
    "!OPENSSL!" x509 -in "!CERT_DIR!\rootCA.crt" -noout -checkend 2592000 >nul 2>&1
    if not errorlevel 1 (
        "!OPENSSL!" pkey -in "!CERT_DIR!\rootCA.key" -noout >nul 2>&1
        if not errorlevel 1 set "CA_VALID=1"
    )
)

set "NEED_CA=1"
if "!OPT_RESET_CA!"=="1" set "NEED_CA=1"
if "!OPT_RESET_CA!"=="0" if "!CA_VALID!"=="1" (
    if "!OPT_AUTO!"=="1" (
        set "NEED_CA=0"
        echo [INFO] Menggunakan Root CA yang sudah ada...
    ) else (
        echo.
        set "CA_ANS="
        set /p "CA_ANS=Root CA sudah ada. Gunakan Root CA yang ada agar HP/OBS tidak perlu install ulang? (Y/n) [Y]: "
        set "NEED_CA=0"
        if /i "!CA_ANS!"=="n" set "NEED_CA=1"
        if /i "!CA_ANS!"=="no" set "NEED_CA=1"
        if /i "!CA_ANS!"=="t" set "NEED_CA=1"
        if /i "!CA_ANS!"=="tidak" set "NEED_CA=1"
    )
)

if "!NEED_CA!"=="1" (
    echo [INFO] Membuat Root CA baru ^(VDO.Ninja Local CA^)...
    (
        echo [req]
        echo default_bits = 3072
        echo prompt = no
        echo default_md = sha256
        echo distinguished_name = dn
        echo x509_extensions = v3_ca
        echo.
        echo [dn]
        echo CN = VDO.Ninja Local CA
        echo.
        echo [v3_ca]
        echo subjectKeyIdentifier = hash
        echo authorityKeyIdentifier = keyid:always,issuer
        echo basicConstraints = critical,CA:TRUE,pathlen:0
        echo keyUsage = critical,keyCertSign,cRLSign
    ) > "!CERT_DIR!\rootCA.cnf"

    "!OPENSSL!" req -x509 -newkey rsa:3072 -sha256 -nodes -days 3650 -config "!CERT_DIR!\rootCA.cnf" -keyout "!CERT_DIR!\rootCA.next.key" -out "!CERT_DIR!\rootCA.next.crt" 2>"!CERT_DIR!\openssl.err.tmp"
    if errorlevel 1 (
        echo [ERROR] Gagal membuat Root CA.
        goto cleanup_cert_fail
    )

    if exist "!CERT_DIR!\rootCA.crt" copy /y "!CERT_DIR!\rootCA.crt" "!CERT_DIR!\rootCA.crt.previous" >nul
    if exist "!CERT_DIR!\rootCA.key" copy /y "!CERT_DIR!\rootCA.key" "!CERT_DIR!\rootCA.key.previous" >nul
    move /y "!CERT_DIR!\rootCA.next.key" "!CERT_DIR!\rootCA.key" >nul
    move /y "!CERT_DIR!\rootCA.next.crt" "!CERT_DIR!\rootCA.crt" >nul
    if exist "!CERT_DIR!\rootCA.srl" del /q "!CERT_DIR!\rootCA.srl" >nul 2>&1
    del /q "!CERT_DIR!\rootCA.cnf" >nul 2>&1
    echo [OK] Root CA baru berhasil dibuat.
)

echo [INFO] Membuat sertifikat server untuk IP !SELECTED_IP!...
(
    echo [req]
    echo default_bits = 2048
    echo prompt = no
    echo default_md = sha256
    echo distinguished_name = dn
    echo.
    echo [dn]
    echo CN = VDO.Ninja Local Server
) > "!CERT_DIR!\server.cnf"

(
    echo authorityKeyIdentifier=keyid,issuer
    echo basicConstraints=critical,CA:FALSE
    echo keyUsage=critical,digitalSignature,keyEncipherment
    echo extendedKeyUsage=serverAuth
    echo subjectAltName=IP:!SELECTED_IP!,IP:127.0.0.1,DNS:localhost
) > "!CERT_DIR!\server.next.ext"

"!OPENSSL!" req -new -newkey rsa:2048 -nodes -sha256 -config "!CERT_DIR!\server.cnf" -keyout "!CERT_DIR!\server.next.key" -out "!CERT_DIR!\server.csr" 2>"!CERT_DIR!\openssl.err.tmp"
if errorlevel 1 (
    echo [ERROR] Gagal membuat kunci privat / CSR server.
    goto cleanup_cert_fail
)

"!OPENSSL!" x509 -req -in "!CERT_DIR!\server.csr" -CA "!CERT_DIR!\rootCA.crt" -CAkey "!CERT_DIR!\rootCA.key" -CAcreateserial -days 397 -sha256 -extfile "!CERT_DIR!\server.next.ext" -out "!CERT_DIR!\server.next.crt" 2>"!CERT_DIR!\openssl.err.tmp"
if errorlevel 1 (
    echo [ERROR] Gagal menandatangani sertifikat server.
    goto cleanup_cert_fail
)

"!OPENSSL!" verify -CAfile "!CERT_DIR!\rootCA.crt" -verify_ip !SELECTED_IP! "!CERT_DIR!\server.next.crt" >nul 2>"!CERT_DIR!\openssl.err.tmp"
if errorlevel 1 (
    echo [ERROR] Verifikasi sertifikat server gagal.
    goto cleanup_cert_fail
)

if exist "!CERT_DIR!\server.crt" copy /y "!CERT_DIR!\server.crt" "!CERT_DIR!\server.crt.previous" >nul
if exist "!CERT_DIR!\server.key" copy /y "!CERT_DIR!\server.key" "!CERT_DIR!\server.key.previous" >nul
move /y "!CERT_DIR!\server.next.crt" "!CERT_DIR!\server.crt" >nul
move /y "!CERT_DIR!\server.next.key" "!CERT_DIR!\server.key" >nul
move /y "!CERT_DIR!\server.next.ext" "!CERT_DIR!\server.ext" >nul
del /q "!CERT_DIR!\server.csr" "!CERT_DIR!\server.cnf" "!CERT_DIR!\openssl.err.tmp" >nul 2>&1
set "CERT_REGENERATED=1"
echo [OK] Sertifikat server berhasil dibuat dan terverifikasi untuk IP !SELECTED_IP!.

:install_trust_store
if "!OPT_NO_INSTALL!"=="1" (
    echo [INFO] Instalasi sertifikat ke Windows Trusted Root dilewati ^(--no-install^).
    goto print_summary
)

set "CA_SHA1="
for /f "usebackq tokens=2 delims==" %%h in (`""!OPENSSL!" x509 -in "!CERT_DIR!\rootCA.crt" -noout -fingerprint -sha1"`) do set "CA_SHA1=%%h"
if defined CA_SHA1 (
    set "CA_SHA1=!CA_SHA1::=!"
    for /f "tokens=*" %%t in ("!CA_SHA1!") do set "CA_SHA1=%%t"
)

set "CA_INSTALLED=0"
if defined CA_SHA1 (
    certutil -user -store Root !CA_SHA1! 2>nul | findstr /i "!CA_SHA1!" >nul
    if not errorlevel 1 set "CA_INSTALLED=1"
    if "!CA_INSTALLED!"=="0" (
        certutil -store Root !CA_SHA1! 2>nul | findstr /i "!CA_SHA1!" >nul
        if not errorlevel 1 set "CA_INSTALLED=1"
    )
)

if "!CA_INSTALLED!"=="1" (
    echo [OK] rootCA.crt sudah dipercaya oleh Windows ^(Chrome/Edge/OBS siap^).
    goto print_summary
)

net session >nul 2>&1
if not errorlevel 1 goto install_machine_store
goto install_user_store

:install_machine_store
echo [INFO] Menginstall rootCA.crt ke Windows Trusted Root ^(Local Machine^)...
certutil -addstore Root "!CERT_DIR!\rootCA.crt" >nul 2>&1
if errorlevel 1 (
    call :warn_manual_install
) else (
    set "CA_NEWLY_INSTALLED=1"
    echo [OK] rootCA.crt berhasil diinstall ke Windows Trusted Root ^(Local Machine^).
)
goto print_summary

:install_user_store
echo [INFO] Menginstall rootCA.crt ke Windows Trusted Root ^(Current User^)...
echo        Jika muncul jendela Security Warning, klik "Yes" untuk mempercayai sertifikat lokal ini.
certutil -user -addstore Root "!CERT_DIR!\rootCA.crt" >nul 2>&1
if errorlevel 1 (
    call :warn_manual_install
) else (
    set "CA_NEWLY_INSTALLED=1"
    echo [OK] rootCA.crt berhasil diinstall ke Windows Trusted Root ^(Current User^).
)

:print_summary
set "CA_SHA256="
for /f "usebackq tokens=2 delims==" %%h in (`""!OPENSSL!" x509 -in "!CERT_DIR!\rootCA.crt" -noout -fingerprint -sha256"`) do set "CA_SHA256=%%h"

echo.
echo ========================================================
echo  RINGKASAN SERTIFIKAT SSL LOKAL
echo ========================================================
echo  IP Server   : !SELECTED_IP!
echo  URL Lokal   : https://!SELECTED_IP!:8443
echo  Root CA     : certs\rootCA.crt
echo  Server Cert : certs\server.crt
echo  Server Key  : certs\server.key
if defined CA_SHA256 echo  SHA-256 CA  : !CA_SHA256!
echo --------------------------------------------------------
if "!CA_NEWLY_INSTALLED!"=="1" (
    echo  PENTING: Tutup total lalu buka ulang Chrome/Edge dan OBS
    echo           agar sertifikat baru terbaca.
)
echo  Untuk HP ^(Android / iPhone^):
echo    Salin HANYA file certs\rootCA.crt ke HP dan install
echo    sebagai CA Certificate. JANGAN pernah salin file .key.
echo    Panduan lengkap: docs\certificates.md
echo ========================================================
echo.
if "!OPT_AUTO!"=="0" pause
exit /b 0

:cleanup_cert_fail
if exist "!CERT_DIR!\openssl.err.tmp" (
    echo.
    type "!CERT_DIR!\openssl.err.tmp"
)
del /q "!CERT_DIR!\rootCA.next.key" "!CERT_DIR!\rootCA.next.crt" "!CERT_DIR!\rootCA.cnf" >nul 2>&1
del /q "!CERT_DIR!\server.next.key" "!CERT_DIR!\server.next.crt" "!CERT_DIR!\server.next.ext" >nul 2>&1
del /q "!CERT_DIR!\server.csr" "!CERT_DIR!\server.cnf" "!CERT_DIR!\openssl.err.tmp" >nul 2>&1
goto fail_exit

:fail_exit
echo.
if "!OPT_AUTO!"=="0" pause
exit /b 1

:show_help
echo Penggunaan: BUAT-SERTIFIKAT.bat [opsi]
echo.
echo Opsi:
echo   --ip ^<IPv4^>    Gunakan alamat IPv4 tertentu tanpa menu pilih adapter
echo   --auto         Mode otomatis ^(tanpa tanya/pause, gunakan Root CA yang ada^)
echo   --if-needed    Lewati pembuatan ulang jika sertifikat untuk IP ini masih valid
echo   --reset-ca     Paksa buat Root CA baru
echo   --no-install   Jangan install rootCA.crt ke Windows Trusted Root
echo   --help, -h     Tampilkan bantuan ini
exit /b 0

:: ============================================================================
:: Subroutines
:: ============================================================================

:warn_manual_install
echo [PERINGATAN] Gagal menginstall rootCA.crt secara otomatis ke Windows Trust Store.
echo              Sertifikat file tetap berhasil dibuat di folder certs\.
echo              Install manual: buka certs\rootCA.crt -^> Install Certificate
echo              -^> Current User -^> Trusted Root Certification Authorities.
exit /b 0

:check_existing_bundle
if not exist "!CERT_DIR!\rootCA.crt" exit /b 1
if not exist "!CERT_DIR!\rootCA.key" exit /b 1
if not exist "!CERT_DIR!\server.crt" exit /b 1
if not exist "!CERT_DIR!\server.key" exit /b 1
"!OPENSSL!" x509 -in "!CERT_DIR!\rootCA.crt" -noout -checkend 2592000 >nul 2>&1
if errorlevel 1 exit /b 1
"!OPENSSL!" x509 -in "!CERT_DIR!\server.crt" -noout -checkend 604800 >nul 2>&1
if errorlevel 1 exit /b 1
"!OPENSSL!" pkey -in "!CERT_DIR!\rootCA.key" -noout >nul 2>&1
if errorlevel 1 exit /b 1
"!OPENSSL!" pkey -in "!CERT_DIR!\server.key" -noout >nul 2>&1
if errorlevel 1 exit /b 1
"!OPENSSL!" verify -CAfile "!CERT_DIR!\rootCA.crt" -verify_ip !SELECTED_IP! "!CERT_DIR!\server.crt" >nul 2>&1
if errorlevel 1 exit /b 1
exit /b 0

:find_openssl
set "OPENSSL="
for /f "delims=" %%p in ('where openssl 2^>nul') do (
    if not defined OPENSSL call :try_openssl "%%~fp"
)
if defined OPENSSL exit /b 0

for /f "delims=" %%g in ('where git 2^>nul') do (
    if not defined OPENSSL (
        for %%r in ("%%~dpg..") do (
            call :try_openssl "%%~fr\ucrt64\bin\openssl.exe"
            call :try_openssl "%%~fr\mingw64\bin\openssl.exe"
            call :try_openssl "%%~fr\mingw32\bin\openssl.exe"
            call :try_openssl "%%~fr\usr\bin\openssl.exe"
        )
    )
)
if defined OPENSSL exit /b 0

if defined ProgramFiles call :try_openssl "!ProgramFiles!\Git\ucrt64\bin\openssl.exe"
if defined ProgramFiles call :try_openssl "!ProgramFiles!\Git\mingw64\bin\openssl.exe"
if defined ProgramFiles call :try_openssl "!ProgramFiles!\Git\usr\bin\openssl.exe"
if defined ProgramFiles(x86) call :try_openssl "!ProgramFiles(x86)!\Git\ucrt64\bin\openssl.exe"
if defined ProgramFiles(x86) call :try_openssl "!ProgramFiles(x86)!\Git\mingw64\bin\openssl.exe"
if defined ProgramFiles(x86) call :try_openssl "!ProgramFiles(x86)!\Git\usr\bin\openssl.exe"
if defined LocalAppData call :try_openssl "!LocalAppData!\Programs\Git\ucrt64\bin\openssl.exe"
if defined LocalAppData call :try_openssl "!LocalAppData!\Programs\Git\mingw64\bin\openssl.exe"
if defined LocalAppData call :try_openssl "!LocalAppData!\Programs\Git\usr\bin\openssl.exe"
if defined ProgramFiles call :try_openssl "!ProgramFiles!\OpenSSL-Win64\bin\openssl.exe"
if defined ProgramFiles call :try_openssl "!ProgramFiles!\OpenSSL-Win32\bin\openssl.exe"
if defined ProgramFiles call :try_openssl "!ProgramFiles!\FireDaemon OpenSSL 3\bin\openssl.exe"
call :try_openssl "C:\OpenSSL-Win64\bin\openssl.exe"
call :try_openssl "C:\OpenSSL-Win32\bin\openssl.exe"
if defined OPENSSL exit /b 0
exit /b 1

:try_openssl
if defined OPENSSL exit /b 0
set "CAND=%~1"
if not defined CAND exit /b 1
if not exist "!CAND!" exit /b 1
"!CAND!" version 2>nul | findstr /i "OpenSSL" >nul
if errorlevel 1 exit /b 1
set "OPENSSL=!CAND!"
exit /b 0

:validate_ip
if not defined IP_TO_CHECK exit /b 1
set "IP_SAFE=!IP_TO_CHECK:"=!"
if not "!IP_SAFE!"=="!IP_TO_CHECK!" exit /b 1
for /f "delims=0123456789." %%z in ("!IP_TO_CHECK!") do exit /b 1

set "OCT_A="
set "OCT_B="
set "OCT_C="
set "OCT_D="
set "OCT_EXTRA="
for /f "tokens=1-5 delims=." %%a in ("!IP_TO_CHECK!") do (
    set "OCT_A=%%a"
    set "OCT_B=%%b"
    set "OCT_C=%%c"
    set "OCT_D=%%d"
    set "OCT_EXTRA=%%e"
)
if defined OCT_EXTRA exit /b 1
if not defined OCT_A exit /b 1
if not defined OCT_B exit /b 1
if not defined OCT_C exit /b 1
if not defined OCT_D exit /b 1
if not "!OCT_A!.!OCT_B!.!OCT_C!.!OCT_D!"=="!IP_TO_CHECK!" exit /b 1

for %%o in ("!OCT_A!" "!OCT_B!" "!OCT_C!" "!OCT_D!") do (
    set "OCT=%%~o"
    if not defined OCT exit /b 1
    for /f "delims=0123456789" %%z in ("!OCT!") do exit /b 1
    if not "!OCT:~1,1!"=="" (
        if "!OCT:~0,1!"=="0" exit /b 1
    )
    if not "!OCT:~3,1!"=="" exit /b 1
    if not "!OCT:~2,1!"=="" (
        if "!OCT!" GTR "255" exit /b 1
    )
)
exit /b 0
