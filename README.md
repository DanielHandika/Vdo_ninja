# VDO.Ninja Local Network (Mode Offline / Wi-Fi Lokal)

Jalankan **VDO.Ninja** langsung di jaringan Wi-Fi atau kabel LAN Anda sendiri **tanpa perlu kuota internet saat live streaming**. Repository ini dibuat agar pengguna Windows bisa menyiapkan dan menyalakan server VDO.Ninja lokal secara praktis—cukup dengan menjalankan satu file.

Cocok untuk:
- Menjadikan **kamera HP sebagai webcam** ke PC / OBS Studio melalui Wi-Fi lokal dengan jeda (*delay*) sangat rendah.
- Acara **live streaming, rekaman multi-kamera, kelas, atau presentasi** di ruangan yang internetnya terbatas atau ingin lebih stabil.
- Pengguna yang ingin solusi siap pakai tanpa harus mengedit kode atau menjalankan banyak perintah rumit secara manual.

---

## Persiapan Sebelum Mulai

Pastikan dua aplikasi gratis berikut sudah terpasang di **PC Windows** yang akan dijadikan server:

1. **Node.js (disarankan versi LTS / 22 ke atas)**  
   Unduh dan pasang dari [nodejs.org](https://nodejs.org/).
2. **Git for Windows** *(sudah termasuk OpenSSL di dalamnya)*  
   Unduh dan pasang dari [git-scm.com/download/win](https://git-scm.com/download/win).  
   *(Alternatif: jika sudah memasang OpenSSL versi Windows secara terpisah, Anda tidak wajib memasang Git.)*

> **Tentang koneksi internet:** Saat **pertama kali** menjalankan `MULAI-SERVER.bat`, PC perlu tersambung ke internet sebentar agar skrip bisa mengunduh komponen pendukung Node.js secara otomatis. Setelah berhasil, pemakaian berikutnya bisa dilakukan **sepenuhnya tanpa internet**.

---

## Alur Penggunaan Singkat

```mermaid
flowchart TD
    A["1. Siapkan Node.js & Git di PC Windows"] --> B["2. Klik dua kali MULAI-SERVER.bat"]
    B --> C["3. Pilih nomor jaringan Wi-Fi / LAN & tunggu server aktif"]
    C --> D["4. Jika pakai HP, pasang file certs/rootCA.crt di HP"]
    D --> E["5. Buka alamat https://IP-ANDA:8443 di HP & PC/OBS"]
```

---

## Cara Kerjanya (Skema Sederhana)

Di mode biasa, VDO.Ninja membutuhkan internet untuk membuka halaman web dan menghubungkan antar perangkat. Dengan repository ini, **PC Windows Anda berperan sebagai pusat lokal**:

```mermaid
flowchart LR
    PC["PC Server Windows (Jalankan MULAI-SERVER.bat)"]
    WIFI["Wi-Fi / Router Lokal yang Sama"]
    HP["HP / Kamera (https://IP-PC:8443/?push=kamera1)"]
    OBS["PC / OBS Studio (https://IP-PC:8443/?view=kamera1)"]

    PC <-->|"Menyiapkan web & jalur koneksi"| WIFI
    HP <-->|"Terhubung ke Wi-Fi yang sama"| WIFI
    OBS <-->|"Terhubung ke Wi-Fi yang sama"| WIFI
    HP <==>|"Video & Suara langsung lewat jaringan lokal (Tanpa kuota internet)"| OBS
```

> **Catatan:** Setelah persiapan pertama selesai, seluruh proses kirim dan tonton video berjalan di jaringan lokal Anda sendiri, tetap lancar meskipun router tidak tersambung ke internet.

---

## Langkah-Langkah Penggunaan

### Langkah 1: Unduh Repository Ini
- Klik tombol hijau **Code** di halaman GitHub ini, lalu pilih **Download ZIP** dan ekstrak ke folder di PC Anda.  
  *(Atau jika memakai Git, jalankan `git clone https://github.com/DanielHandika/Vdo_ninja.git`)*

### Langkah 2: Jalankan `MULAI-SERVER.bat`
Buka folder hasil unduhan, lalu **klik dua kali file `MULAI-SERVER.bat`**.

Skrip ini akan mengerjakan semuanya secara berurutan untuk Anda:
1. **Mengecek komponen pendukung** — Jika baru pertama kali dijalankan dan folder `node_modules` belum ada, skrip akan otomatis menjalankan `npm install`.
2. **Menampilkan daftar jaringan di PC Anda** — Pilih nomor yang sesuai dengan koneksi **Wi-Fi** atau **Ethernet/LAN** yang sedang tersambung dengan perangkat lain (jika ragu, biasanya nomor `1` lalu tekan `Enter`).
3. **Membuat & memasang sertifikat keamanan lokal otomatis** — Browser modern tidak mengizinkan kamera/mikrofon di halaman tanpa `https://`. Skrip akan memanggil `BUAT-SERTIFIKAT.bat` untuk membuat sertifikat lokal dan memasangnya di Windows agar Chrome, Edge, dan OBS tidak memblokir koneksi.
   - *Jika muncul jendela **Security Warning** dari Windows saat pertama kali memasang sertifikat, klik **Yes**.*
   - *Jika baru pertama kali terpasang, **tutup total lalu buka ulang** browser (Chrome/Edge) dan OBS agar sertifikat baru terbaca.*
4. **Menyalakan server VDO.Ninja** — Di akhir proses, jendela hitam akan menampilkan alamat yang siap dibuka, contohnya:
   ```text
   https://192.168.1.28:8443
   ```

> **Penting:** Biarkan jendela `MULAI-SERVER.bat` tetap terbuka selama Anda menggunakan VDO.Ninja. Jika jendela ditutup, server ikut berhenti.

### Langkah 3: Pasang Sertifikat di HP (Jika Memakai HP / Perangkat Lain)
Karena server ini berjalan secara lokal dengan alamat IP pribadi (bukan domain publik seperti `.com`), HP atau perangkat lain perlu mengenali sertifikat keamanan lokal dari PC server agar kamera dan mikrofon bisa dipakai.

1. Dari folder proyek di PC, salin **HANYA file `certs/rootCA.crt`** ke HP Anda (bisa lewat kabel USB, Bluetooth, atau kirim file lokal).
   > **Peringatan Keamanan:** **Jangan pernah** menyalin atau membagikan file yang berakhiran `.key` (`rootCA.key` atau `server.key`) ke perangkat lain. File `.key` harus tetap aman di PC server saja.
2. Pasang `rootCA.crt` di perangkat Anda:
   - **Android:** Buka **Settings / Pengaturan** → cari **Install a certificate** atau **Encryption & credentials** → pilih **CA certificate** → pilih file `rootCA.crt` → tutup total lalu buka ulang Chrome.
   - **iPhone / iPad:** Buka file `rootCA.crt` → masuk **Settings → Profile Downloaded** (atau **General → VPN & Device Management**) untuk memasang profilnya → lalu wajib buka **Settings → General → About → Certificate Trust Settings** dan aktifkan kepercayaan penuh untuk sertifikat tersebut.
   - **Laptop/PC lain atau panduan lebih rinci:** Lihat panduan lengkap di [docs/certificates.md](docs/certificates.md).

### Langkah 4: Mulai Kirim Kamera & Tonton di OBS / Browser
Pastikan semua perangkat terhubung ke **Wi-Fi / jaringan lokal yang sama** (matikan sementara data seluler di HP jika perlu, dan hindari jaringan *Guest Wi-Fi*).

Misalkan alamat yang tampil di `MULAI-SERVER.bat` adalah `https://192.168.1.28:8443`:

- **Di HP (sebagai Kamera / Pengirim):**  
  Buka browser lalu masuk ke:
  ```text
  https://192.168.1.28:8443/?push=kamera1
  ```
  Izinkan akses kamera dan mikrofon, lalu mulai siaran. *(Nama `kamera1` bebas diganti sesuai keinginan, misalnya `kamera2`, `hp_depan`, dll.)*

- **Di PC / OBS Studio (sebagai Penonton / Penerima):**  
  Buka di browser atau tempel sebagai **Browser Source** di OBS:
  ```text
  https://192.168.1.28:8443/?view=kamera1
  ```

- **Atau gunakan halaman menu utama:**  
  Buka `https://192.168.1.28:8443` untuk membuat room, mengatur kamera, atau menyalin tautan langsung dari tampilan web VDO.Ninja.

---

## Penjelasan Isi Folder Repository

Agar lebih terbuka dan mudah dipahami, berikut fungsi dari file dan folder utama di repository ini:

| File / Folder | Fungsi |
|---|---|
| `MULAI-SERVER.bat` | Tombol utama untuk pengguna Windows. Otomatis cek Node.js, install paket pendukung bila perlu, pilih IP jaringan, buat sertifikat, dan jalankan server. |
| `BUAT-SERTIFIKAT.bat` | Skrip otomatis pembuat sertifikat HTTPS lokal (`rootCA.crt` & `server.crt`). Bisa juga dijalankan langsung jika ingin ganti IP atau reset sertifikat (`BUAT-SERTIFIKAT.bat --help`). |
| `server.js` | Program server lokal (menjalankan web VDO.Ninja sekaligus jalur penghubung antar perangkat di port `8443`). |
| `site/` | Berisi halaman web VDO.Ninja versi offline yang sudah disiapkan agar otomatis memakai server lokal Anda. |
| `certs/` | Folder tempat menyimpan sertifikat keamanan lokal (otomatis dibuat saat `MULAI-SERVER.bat` atau `BUAT-SERTIFIKAT.bat` dijalankan). |
| `docs/` | Dokumentasi tambahan lengkap (panduan sertifikat per perangkat, OBS, Docker, Linux, dan pemeliharaan). |

---

## Masalah yang Sering Terjadi & Solusinya

- **Browser menampilkan "Your connection is not private" / kamera ditolak:**  
  Pastikan `certs/rootCA.crt` sudah dipasang di perangkat tersebut (dan khusus iPhone sudah diaktifkan di *Certificate Trust Settings*). Setelah dipasang, **tutup total** browser/OBS lalu buka kembali.
- **HP tidak bisa membuka alamat `https://192.168.x.x:8443`:**  
  1. Pastikan jendela `MULAI-SERVER.bat` masih terbuka dan berjalan.
  2. Pastikan HP dan PC berada di **Wi-Fi/router yang sama** (bukan jaringan *Guest*).
  3. Periksa **Windows Firewall** di PC server: pastikan akses jaringan untuk **Node.js** / port `8443` diizinkan, atau ubah profil Wi-Fi Windows dari *Public* ke *Private*.
- **Alamat IP PC berubah setelah restart router/Wi-Fi:**  
  Jalankan ulang `MULAI-SERVER.bat` dan pilih IP yang baru. Skrip akan otomatis memperbarui sertifikat server untuk IP baru tersebut, dan **HP tidak perlu pasang ulang `rootCA.crt`** selama folder `certs/` tidak dihapus. *(Untuk pemakaian rutin, disarankan mengunci IP PC lewat pengaturan DHCP Reservation di router.)*

---

## Panduan Tambahan (Opsional)

Jika Anda ingin menggunakan Linux, Docker, OBS tingkat lanjut, atau membutuhkan detail teknis lainnya, silakan baca dokumentasi di folder `docs/`:
- [Panduan Sertifikat Per Perangkat (Windows, Android, iPhone, macOS, Linux)](docs/certificates.md)
- [Pengaturan OBS Studio & Aplikasi Tambahan](docs/devices.md)
- [Pemeliharaan & Pembaruan Sertifikat](docs/maintenance.md)
- [Penggunaan dengan Docker (Opsional)](docs/docker.md)
- [Pemecahan Masalah (Troubleshooting)](docs/troubleshooting.md)

---

## Terima Kasih & Shout-Out

Proyek ini tidak akan ada tanpa karya luar biasa dari para pengembang aslinya. Terima kasih sebesar-besarnya kepada:

- **[VDO.Ninja](https://github.com/steveseguin/vdo.ninja)** oleh **Steve Seguin** & para kontributor — atas aplikasi video/audio *low-latency* berbasis browser yang gratis, open-source, dan sangat bermanfaat bagi kreator maupun komunitas.
- **[offline_deployment](https://github.com/steveseguin/offline_deployment)** oleh **Steve Seguin** — atas fondasi server lokal, konfigurasi halaman offline, dan panduan teknis yang menjadi dasar utama repository ini sehingga bisa dikembangkan lebih lanjut agar praktis dijalankan di Windows.

---

## Lisensi & Atribusi

- **Lisensi Repository Utama (`AGPL-3.0-only`):**  
  Secara keseluruhan, repository ini dilisensikan di bawah **GNU Affero General Public License v3.0 (`AGPL-3.0-only`)** — lihat teks lengkapnya di [LICENSE](LICENSE). Lisensi ini mengikuti kode upstream **[VDO.Ninja](https://github.com/steveseguin/vdo.ninja)** (`Copyright (c) 2020-2026 Steve Seguin`, lihat [site/LICENCE.md](site/LICENCE.md)) dan **[`steveseguin/websocket_server`](https://github.com/steveseguin/websocket_server)** yang digunakan di [server.js](server.js).

- **Catatan Modifikasi (AGPL-3.0 §5(a)):**  
  Repository ini dimodifikasi pada tahun **2026** oleh **Daniel Handika** berdasarkan [`steveseguin/offline_deployment`](https://github.com/steveseguin/offline_deployment) dan [`steveseguin/vdo.ninja`](https://github.com/steveseguin/vdo.ninja), meliputi penambahan pemeriksaan & instalasi dependensi npm otomatis serta rute `launcher.html` di [server.js](server.js), skrip otomasi Windows, antarmuka launcher lokal, dan dokumentasi berbahasa Indonesia.

- **Izin Tambahan Lisensi MIT untuk 3 File Orisinal:**  
  Tiga file orisinal yang ditulis sendiri oleh **Daniel Handika** (`Copyright (c) 2026 Daniel Handika`) berikut ini secara terpisah juga diberikan di bawah **[Lisensi MIT](docs/LICENSE-MIT)**:
  - [`MULAI-SERVER.bat`](MULAI-SERVER.bat)
  - [`BUAT-SERTIFIKAT.bat`](BUAT-SERTIFIKAT.bat)
  - [`site/launcher.html`](site/launcher.html)

  *Catatan:* Izin **MIT** ini berlaku **hanya** untuk ketiga file orisinal tersebut dan tidak mengubah lisensi kode VDO.Ninja di folder `site/`, [server.js](server.js), maupun komponen pihak ketiga di dalam `site/thirdparty/` (yang masing-masing tetap tunduk pada lisensinya sendiri).
