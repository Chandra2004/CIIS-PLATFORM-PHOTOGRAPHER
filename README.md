# ciis-app

Satu proyek Flutter untuk dua aplikasi Android:

| Flavor | Aplikasi | Paket Android | Titik masuk |
|---|---|---|---|
| `ciis` | Ciis (pelanggan) | `id.ciis.app` | `lib/main_ciis.dart` |
| `mitra` | Ciis Mitra (fotografer) | `id.ciis.mitra` | `lib/main_mitra.dart` |

Rancangan ada di folder induk (`PRD.md`, `ARCHITECTURE.md`, `DESIGN.md`). Tema dan token desain di `lib/app/tema.dart`.

## Menjalankan

```bash
flutter pub get
flutter run --flavor ciis -t lib/main_ciis.dart
flutter run --flavor mitra -t lib/main_mitra.dart

# API lain (misalnya server demo)
flutter run --flavor ciis -t lib/main_ciis.dart --dart-define=ALAMAT_API=https://api.ciis.id/api/v1

# Masuk dengan Google: Client ID jenis Web yang sama dengan GOOGLE_CLIENT_IDS di server
flutter run --flavor ciis -t lib/main_ciis.dart --dart-define=GOOGLE_SERVER_CLIENT_ID=xxx.apps.googleusercontent.com
```

Emulator Android membuka server laptop lewat `http://10.0.2.2:8000`.

Tanpa `GOOGLE_SERVER_CLIENT_ID`, tombol **Lanjutkan dengan Google** hanya menampilkan "Masuk dengan Google belum disiapkan". Di Google Cloud juga perlu Client ID jenis Android untuk tiap paket (`id.ciis.app` dan `id.ciis.mitra`) dengan SHA-1 kunci tanda tangan aplikasi.

## Struktur

```
lib/
  main_ciis.dart, main_mitra.dart
  app/        tema, flavor, router
  core/       klien API, penyimpanan aman, format Rupiah dan tanggal
  ui/         komponen bersama
  features/   fitur per bagian (auth, search, booking, orders, ...)
```
