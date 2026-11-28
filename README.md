# Barang Baik – Cerita Baru

Prototype marketplace barang bekas dengan Flutter dan SQLite lokal.

## Fitur demo
- Registrasi dan login dengan role user/admin.
- Beranda, pencarian produk, kategori, detail produk, favorit.
- Upload foto produk dari galeri; produk baru menunggu persetujuan admin.
- Chat pembeli-penjual tersimpan di SQLite perangkat (bukan real-time internet).
- Buat pesanan dengan COD atau transfer bank simulasi. Tidak ada pembayaran sungguhan.
- Riwayat transaksi pengguna.
- Dashboard admin: statistik, moderasi produk, manajemen pengguna, dan status transaksi.

## Akun admin demo
- Email: `admin@barangbaik.local`
- Password: `admin123`

Daftar akun user melalui halaman registrasi. Produk contoh dibuat oleh akun admin, sehingga user yang baru mendaftar dapat mencoba chat dan membuat pesanan pada produk contoh.

## Menjalankan di komputer
Pastikan Flutter SDK dan Android SDK telah terpasang, lalu dari folder project jalankan:

```bash
flutter create --platforms=android .
flutter pub get
flutter run
```

## Build APK

```bash
flutter build apk --release
```

APK akan berada di `build/app/outputs/flutter-apk/app-release.apk`.

Project ini belum menyertakan APK hasil kompilasi. APK harus dibangun dengan Flutter SDK dan Android SDK. Workflow GitHub Actions tersedia di `.github/workflows/build-apk.yml` untuk membangun APK setelah project di-push ke GitHub.

## Batasan penting
SQLite berjalan lokal di satu perangkat. Data tidak tersinkron antarponsel. Chat bukan real-time melalui internet; pesan baru terlihat saat layar dimuat ulang/dibuka kembali. Transfer bank adalah simulasi, tanpa payment gateway dan tanpa perpindahan uang. Untuk marketplace produksi/multi-user dibutuhkan backend/API, database server, layanan chat realtime, dan payment gateway.

Akun admin demo dan penyimpanan autentikasi ini hanya untuk pengujian. Jangan gunakan sebagai sistem produksi.
