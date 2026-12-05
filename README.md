<div align="center">

# ChenJian · 陈笺

**Menata Catatan & Brankas Kredensial Mandiri untuk Android dan Windows**

[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.14+-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20Windows-1F3D3A?style=flat-square)](#)
[![Encryption](https://img.shields.io/badge/Vault-AES--256--GCM-B53D2A?style=flat-square)](#arsitektur-keamanan--sinkronisasi)

</div>

---

**ChenJian** (*Chen* 陈 = menata, *Jian* 笺 = kertas catatan) menggabungkan **pencatatan harian berkecepatan instan** dan **brankas akun/kredensial terisolasi** dalam satu codebase adaptif untuk mobile dan desktop. Catatan biasa langsung siap ditulis begitu aplikasi dibuka, sementara akun penting, PIN transaksi, dan API key tetap terpisah mandiri di balik enkripsi *zero-knowledge*.

## Fitur Utama

| Ruang | Cakupan Fitur |
| :--- | :--- |
| **Ruang Catatan** | Buka instan tanpa hambatan kunci • Editor teks bersih + mode baca rapi (*heading*, *quote*, *highlight*, blok kode *1-tap copy*) • Checklist interaktif dengan sub-item & pengurutan otomatis item selesai • Folder, `#tag`, Pin, Arsip, Sampah (30 hari), Riwayat Revisi lokal, dan opsi kunci enkripsi per catatan. |
| **Ruang Akun Mandiri** | Terkunci Biometrik (Sidik Jari / Face / Windows Hello) & Master PIN • **35+ Logo Brand Vektor Offline** (Google, sosial media, bank/e-wallet Indonesia, provider cloud/AI) + upload logo kustom • Mode *Group by Brand* • 3 preset terstruktur: **Akun Umum**, **Bank & E-Wallet** (PIN transaksi terpisah), dan **API & Secret Key** (dengan *environment* & tanggal kedaluwarsa) • Relasi **Login Via** dua arah • **2FA Authenticator (TOTP)** bawaan & pelacak *Recovery Codes*. |
| **Sync & Cadangan** | Sinkronisasi otomatis **Google Drive (`appDataFolder`)** berbasis *Hybrid Logical Clock (HLC)* untuk penggabungan bebas bentrok antar-perangkat • Ekspor & impor 1 file cadangan portabel **`.cjvault`**. |

## Arsitektur Keamanan & Sinkronisasi

- **Local-First SQLite (`WAL Mode`):** Seluruh operasi baca/tulis dieksekusi langsung ke database lokal tanpa ketergantungan jaringan.
- **Zero-Knowledge Encryption:** Data di Ruang Akun (serta catatan yang dikunci) dienkripsi menggunakan `AES-256-GCM` dengan *Data Encryption Key (DEK)* 256-bit yang dibungkus oleh kunci turunan `PBKDF2-HMAC-SHA256` (120.000 iterasi). Server perantara sinkronisasi hanya menyimpan *ciphertext*.
- **Proteksi Perangkat:** Blokir tangkapan layar (`FLAG_SECURE`) otomatis saat membuka Ruang Akun di Android, penguncian otomatis saat berpindah aplikasi, serta penyalinan kredensial sensitif yang otomatis membersihkan *clipboard* setelah 30 detik.

## Persiapan & Menjalankan Proyek

### Prasyarat
- **Flutter SDK** `>= 3.50.0` (Dart `>= 3.14.0`)
- **Windows:** Visual Studio C++ Desktop Build Tools & *Developer Mode* aktif
- **Android:** Android SDK 34+

### Konfigurasi Google Drive Sync (Opsional)
Aplikasi berjalan 100% penuh secara lokal tanpa konfigurasi tambahan. Untuk mengaktifkan fitur sinkronisasi Google Drive (`drive.appdata`):

1. Salin berkas contoh konfigurasi OAuth:
   ```bash
   cp assets/config/oauth.example.json assets/config/oauth.local.json
   ```
2. Isi `desktopClientId`, `desktopClientSecret` (tipe *Desktop app*), `androidClientId` (tipe *Android*), dan `webClientId` (tipe *Web application*) dari Google Cloud Console. Berkas `oauth.local.json` diabaikan oleh Git demi keamanan kredensial.

### Perintah Jalankan & Build

```bash
# Unduh dependensi
flutter pub get

# Jalankan pengujian unit (kriptografi, TOTP, HLC, SQLite merge)
flutter test

# Jalankan atau build untuk Windows Desktop
flutter run -d windows
flutter build windows --release

# Jalankan atau build untuk Android
flutter run -d android
flutter build apk --release
```

## Pintasan Keyboard (Windows Desktop)

| Pintasan | Aksi |
| :--- | :--- |
| `Ctrl + N` | Buat catatan teks baru |
| `Ctrl + Shift + N` | Buat checklist baru |
| `Ctrl + L` | Kunci Ruang Akun seketika |
| `Ctrl + 1 / 2 / 3` | Pindah tab (`Catatan` / `Ruang Akun` / `Setelan`) |

## Struktur Direktori Inti

```text
lib/
├── config/       # Pemuat konfigurasi OAuth lokal
├── core/         # Kriptografi AES-GCM, TOTP, HLC, katalog SVG brand, keamanan OS
├── data/         # Penyimpanan lokal SQLite (WAL) & penggabungan HLC
├── models/       # Model data Catatan, Checklist, Akun, Finansial, dan API Key
├── state/        # Pengelola state reaktif & orkestrasi sinkronisasi
├── sync/         # Mesin sinkronisasi E2EE Google Drive (appDataFolder)
└── ui/           # Shell adaptif (Mobile & Split-Pane Desktop), tema, editor, & brankas
```
