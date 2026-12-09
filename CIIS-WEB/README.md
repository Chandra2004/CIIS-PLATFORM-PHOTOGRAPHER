# ciis-server

Backend Ciis: REST API untuk aplikasi Ciis dan Ciis Mitra, website admin, web Mitra, dan website pemasaran (Inertia SPA + Vue; Blade hanya untuk halaman akar Inertia, email, dan PDF). Laravel 12, PHP 8.5, MySQL.

Rancangan lengkap ada di folder induk: `PRD.md`, `ARCHITECTURE.md`, `SCHEMA.md`, `API.md`, `RULES.md`.

## Menjalankan di laptop

```bash
# 1. Nyalakan MySQL (manual, tidak otomatis saat laptop menyala)
mysql.server start

# 2. Pasang paket (sekali saja)
composer install

# 3. Buat ulang database dan isi data contoh
php artisan migrate:fresh --seed

# 4. Jalankan server
php artisan serve

# 4b. (Opsional) Kedaluwarsa otomatis pesanan tiap menit, di terminal terpisah
php artisan schedule:work

# 5. Selesai bekerja
mysql.server stop
```

- API: `http://127.0.0.1:8000/api/v1`
- Website admin: `http://127.0.0.1:8000/admin` (Inertia + Vue). Akun contoh `mada@contoh.test`, password `ADMIN_PASSWORD_LOKAL` di `.env`. Masuk pertama kali meminta pasang Google Authenticator dan menampilkan 10 kode cadangan sekali saja.
- Setelah mengubah file Vue atau CSS: `npm run build` (atau `npm run dev` selama mengerjakan tampilan).

## Halaman admin yang sudah ada

| Path | Fungsi |
|---|---|
| `/admin/masuk` | Email + password |
| `/admin/pasang-verifikasi` | Pasang Google Authenticator (pertama kali) |
| `/admin/kode-cadangan` | 10 kode cadangan, tampil sekali |
| `/admin/kode` | Kode 6 digit authenticator atau kode cadangan |
| `/admin` | Beranda: jumlah pengajuan menunggu, daftar perlu tindakan |
| `/admin/verifikasi` | Antrean pengajuan fotografer (menunggu, disetujui, perlu perbaikan) |
| `/admin/verifikasi/{id}` | Periksa 6 bagian, lihat KTP dan selfie, setujui atau tolak per bagian |
| `/admin/verifikasi` (tab Menunggu) | Centang beberapa pengajuan lalu Setujui sekaligus |
| `/admin/admin` | Admin dan peran (hanya super admin): Tambah admin lewat undangan email, ubah peran, kirim ulang undangan |
| `/admin/undangan/{token}` | Calon admin menerima undangan (berlaku 48 jam, sekali pakai), buat password, lalu pasang Google Authenticator |

Admin keluar otomatis setelah 30 menit tidak aktif. Menu dan halaman mengikuti hak peran; halaman di luar hak menampilkan 403 Tidak punya akses. Email (`MAIL_MAILER=log`) dicetak ke `storage/logs/laravel.log`, termasuk link undangan admin.
- Kode OTP selama pengembangan dicetak ke `storage/logs/laravel.log` (`OTP_DRIVER=log`).

## Pencarian (Tahap 1c)

- `GET /api/v1/home`, `/search/suggest`, `/photographers` (filter kota, tanggal, kategori atau jenis foto, harga, rating, instant booking, urutan), `/photographers/{slug}` beserta `availability`, `slots`, `reviews`, `alternatives`. Boleh tanpa token.
- `GET/POST/DELETE /api/v1/me/favorites` dan `GET/DELETE /api/v1/me/search-history` (butuh token).
- Jam kosong dihitung `app/Services/LayananJadwal.php`: jam kerja per hari (bawaan 08.00 sampai 20.00 kalau fotografer belum mengatur), tanggal diblokir, dan pesanan aktif ditambah jeda antar sesi.
- Urutan Terdekat dan peta menunggu Google Maps API key (lokasi acara).

## Pesan dan bayar (Tahap 1d)

- Pelanggan: `POST /orders/quote`, `POST /orders` (jam ditahan 15 menit), `GET /orders`, `GET /orders/{code}`, `GET /orders/{code}/payment-status`, `POST /orders/{code}/cancel` (hanya yang belum dibayar), `GET /vouchers/available`, `POST /vouchers/check`.
- Mitra: `PUT /mitra/status` (sakelar Online), `GET /mitra/home`, `GET /mitra/orders`, `GET /mitra/orders/{code}`, `POST /mitra/orders/{code}/confirm`, `POST /mitra/orders/{code}/reject`.
- Webhook: `POST /api/v1/webhooks/midtrans` (tanda tangan SHA512 dicek, aman dikirim berulang).
- Status pesanan hanya berubah lewat `app/Services/OrderStateMachine.php` dan selalu menulis `order_events`.
- `PAYMENT_DRIVER=palsu` (bawaan lokal): halaman bayar adalah simulasi di `/bayar-palsu/{id}` dengan pilihan berhasil, ditolak bank, masih diproses, dan waktu habis. Tidak pernah aktif di produksi.
- `PAYMENT_DRIVER=midtrans`: isi `MIDTRANS_SERVER_KEY` dan `MIDTRANS_CLIENT_KEY` dengan kunci **sandbox** (diawali `SB-`). Kunci lain ditolak selama bukan produksi. Webhook Midtrans tidak bisa menjangkau laptop, jadi status juga dicek langsung ke Midtrans saat aplikasi membuka `payment-status` dan oleh `ciis:bersihkan-pesanan`.
- Masuk dengan Google: isi `GOOGLE_CLIENT_IDS` dengan Client ID dari Google Cloud (OAuth, jenis Web), dipisah koma kalau lebih dari satu. Selama kosong, `/auth/google` selalu menolak dengan `google_tidak_sah`. Uji Pest memakai pemeriksa palsu, jadi tidak butuh internet.
- Voucher contoh milik Brian: `WISUDAITATS` (Rp50.000, minimal Rp300.000), `LANGGANAN10` (10%), `PREWED11` (kuota habis).

## Data contoh

Hanya nama anggota kelompok (RULES 8.3): Rizal Oktavian Wibowo (pelanggan, 0812 3456 7890), Brian Yudha Alfid Prawira (fotografer, instant booking, Pro, 0812 3456 7891), Chandra Tri Antomo (fotografer, konfirmasi manual, 0812 3456 7892), Alfid Prawira (fotografer, 0812 3456 7894), Oktavian Wibowo (pelanggan, 0812 3456 7893), Mada Akhmad Zulfi Hizaghi (super admin). Ketiga fotografer punya album portofolio (foto dari `database/seeders/foto-contoh`) dan 10 ulasan dari pesanan selesai. Semua fotografer contoh libur hari Kamis.

## Aturan

- Kunci rahasia hanya di `.env`, tidak pernah masuk Git.
- Midtrans hanya kunci sandbox selama pengembangan dan tahap demo.
- Kolom pilihan disimpan sebagai teks biasa dan divalidasi lewat Enum PHP di `app/Enums`, bukan `ENUM` MySQL.
