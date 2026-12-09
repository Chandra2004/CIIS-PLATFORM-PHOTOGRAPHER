<?php

namespace Database\Seeders;

use App\Enums\StatusPengajuan;
use App\Models\BankAccount;
use App\Models\Category;
use App\Models\City;
use App\Models\District;
use App\Models\HomeBanner;
use App\Models\Order;
use App\Models\Photographer;
use App\Models\PhotoType;
use App\Models\Review;
use App\Models\User;
use App\Models\Voucher;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Storage;

// Data contoh hanya memakai nama anggota kelompok (RULES 8.3). Nomor HP disimpan +62, tampil 0812 3456 789x.
class PenggunaContohSeeder extends Seeder
{
    public function run(): void
    {
        $sekarang = now();
        User::create(['phone' => '+6281234567890', 'phone_verified_at' => $sekarang, 'name' => 'Rizal Oktavian Wibowo', 'email' => 'rizal@contoh.test', 'email_verified_at' => $sekarang]);
        User::create(['phone' => '+6281234567893', 'phone_verified_at' => $sekarang, 'name' => 'Oktavian Wibowo', 'email' => 'oktavian@contoh.test']);

        $surabaya = City::where('name', 'Surabaya')->firstOrFail();
        $jenis = fn (string $nama) => PhotoType::where('name', $nama)->firstOrFail()->id;

        $fotografer = [
            [
                'user' => ['phone' => '+6281234567891', 'name' => 'Brian Yudha Alfid Prawira', 'email' => 'brian@contoh.test'],
                'profil' => ['display_name' => 'Brian Yudha Alfid Prawira', 'slug' => 'brianyudha', 'experience_years' => 5, 'style' => 'Natural, cahaya sore',
                    'bio' => 'Fotografer prewedding dan wisuda di Surabaya sejak 2021. Suka cahaya sore dan pose yang santai.',
                    'booking_mode' => 'instan', 'sessions_done' => 214, 'is_experienced' => true,
                    'watermark_text' => 'Brian Yudha', 'pro_until' => $sekarang->copy()->addMonths(3)],
                'kecamatan' => 'Wonokromo',
                'jenis' => ['Prewedding', 'Wisuda', 'Keluarga', 'Pernikahan'],
                // [kategori, nama, harga, jam, foto edit, keterangan]
                'paket' => [
                    ['Prewedding & Pernikahan', 'Prewedding Dasar', 600000, 3, 45, null],
                    ['Prewedding & Pernikahan', 'Prewedding Lengkap', 1200000, 5, 80, '2 lokasi'],
                    ['Wisuda', 'Wisuda Kampus', 200000, 1, 20, null],
                    ['Keluarga & Potret', 'Keluarga Santai', 350000, 2, 30, null],
                ],
                'album' => [
                    ['Prewedding Taman Bungkul', 'Prewedding & Pernikahan', 'Taman Bungkul', '2026-10-01', ['prewedding.jpg', 'pre-01.jpg', 'pre-02.jpg', 'pre-03.jpg', 'pre-04.jpg', 'pre-05.jpg', 'pre-06.jpg', 'pre-07.jpg', 'pre-08.jpg', 'pre-09.jpg']],
                    ['Akad di rumah joglo', 'Prewedding & Pernikahan', 'Wonokromo', '2026-09-01', ['pernikahan.jpg', 'nik-01.jpg', 'nik-02.jpg', 'nik-03.jpg', 'nik-04.jpg', 'nik-05.jpg', 'nik-06.jpg', 'nik-07.jpg', 'nik-08.jpg', 'nik-09.jpg']],
                    ['Kumpul keluarga Lebaran', 'Keluarga & Potret', 'Rungkut', '2026-04-01', ['kel-01.jpg', 'kel-02.jpg', 'kel-03.jpg', 'kel-04.jpg', 'kel-05.jpg']],
                ],
                'rekening' => ['bank_code' => 'BCA', 'account_number' => '1234564821', 'account_last4' => '4821'],
            ],
            [
                'user' => ['phone' => '+6281234567892', 'name' => 'Chandra Tri Antomo', 'email' => 'chandra@contoh.test'],
                'profil' => ['display_name' => 'Chandra Tri Antomo', 'slug' => 'chandratri', 'experience_years' => 3, 'style' => 'Dokumenter, warna hangat',
                    'bio' => 'Dokumentasi acara dan keluarga. Datang lebih awal untuk cek cahaya lokasi.',
                    'booking_mode' => 'manual', 'sessions_done' => 83,
                    'watermark_text' => 'Chandra Tri'],
                'kecamatan' => 'Gubeng',
                'jenis' => ['Ulang tahun', 'Event dan dokumentasi', 'Keluarga', 'Wisuda'],
                'paket' => [
                    ['Acara', 'Acara 3 Jam', 600000, 3, 45, null],
                    ['Keluarga & Potret', 'Keluarga Santai', 300000, 2, 30, null],
                    ['Wisuda', 'Wisuda Kampus', 150000, 1, 15, null],
                ],
                'album' => [
                    ['Ulang tahun ke-6', 'Acara', 'Gubeng', '2026-09-01', ['ulang-tahun.jpg', 'sesi-01.jpg', 'sesi-02.jpg', 'sesi-03.jpg', 'sesi-04.jpg', 'sesi-05.jpg', 'sesi-06.jpg', 'sesi-07.jpg', 'sesi-08.jpg', 'sesi-09.jpg', 'sesi-10.jpg', 'sesi-11.jpg', 'sesi-12.jpg']],
                    ['Seminar kampus', 'Acara', 'Sukolilo', '2026-08-01', ['seminar.jpg']],
                    ['Foto keluarga di rumah', 'Keluarga & Potret', 'Gubeng', '2026-06-01', ['keluarga.jpg', 'kel-06.jpg', 'kel-07.jpg', 'kel-08.jpg', 'kel-09.jpg']],
                ],
                'rekening' => ['bank_code' => 'BNI', 'account_number' => '0987651207', 'account_last4' => '1207'],
            ],
            [
                'user' => ['phone' => '+6281234567894', 'name' => 'Alfid Prawira', 'email' => 'alfid.prawira@contoh.test'],
                'profil' => ['display_name' => 'Alfid Prawira', 'slug' => 'alfidprawira', 'experience_years' => 2, 'style' => 'Ceria, candid',
                    'bio' => 'Foto keluarga dan ulang tahun anak. Sabar menunggu momen yang pas.',
                    'booking_mode' => 'instan', 'sessions_done' => 31, 'watermark_text' => 'Alfid Foto'],
                'kecamatan' => 'Rungkut',
                'jenis' => ['Keluarga', 'Ulang tahun', 'Wisuda', 'Prewedding'],
                'paket' => [
                    ['Keluarga & Potret', 'Keluarga Ceria', 200000, 1, 20, null],
                    ['Acara', 'Ulang Tahun Anak', 400000, 2, 30, 'Dekorasi tidak termasuk'],
                    ['Wisuda', 'Wisuda Hemat', 175000, 2, 30, null],
                    ['Prewedding & Pernikahan', 'Prewedding Hemat', 500000, 2, 30, null],
                ],
                'album' => [
                    ['Ulang tahun di rumah', 'Acara', 'Rungkut', '2026-07-01', ['sesi-04.jpg', 'sesi-05.jpg', 'sesi-06.jpg', 'sesi-01.jpg', 'sesi-02.jpg']],
                    ['Keluarga besar', 'Keluarga & Potret', 'Rungkut', '2026-05-01', ['kel-03.jpg', 'kel-04.jpg', 'kel-05.jpg', 'kel-06.jpg']],
                ],
                'rekening' => ['bank_code' => 'MANDIRI', 'account_number' => '1400012340099', 'account_last4' => '0099'],
            ],
        ];

        foreach ($fotografer as $data) {
            $user = User::create($data['user'] + ['phone_verified_at' => $sekarang, 'email_verified_at' => $sekarang]);
            $kec = District::where('name', $data['kecamatan'])->firstOrFail();
            $p = $user->photographer()->create($data['profil'] + [
                'district_id' => $kec->id, 'base_lat' => $kec->lat, 'base_lng' => $kec->lng,
                'application_status' => StatusPengajuan::Disetujui, 'is_online' => true,
            ]);
            $p->cities()->attach($surabaya);
            foreach ($data['jenis'] as $nama) {
                $p->services()->create(['photo_type_id' => $jenis($nama)]);
            }
            foreach ($data['paket'] as $urut => [$kategori, $nama, $harga, $jam, $foto, $ket]) {
                $p->packages()->create(['category_id' => Category::where('name', $kategori)->value('id'), 'name' => $nama, 'price' => $harga,
                    'duration_hours' => $jam, 'edit_count' => $foto, 'note' => $ket, 'sort' => $urut]);
            }
            foreach ([1, 2, 3, 5, 6, 7] as $hari) { // Kamis libur
                $p->availabilityRules()->create(['weekday' => $hari, 'start_time' => $hari >= 6 ? '06:00' : '08:00', 'end_time' => $hari >= 5 ? '21:00' : '17:00']);
            }
            $p->equipment()->createMany([
                ['type' => 'kamera', 'brand_model' => 'Sony A7 IV', 'megapixel' => 33, 'status' => 'disetujui'],
                ['type' => 'lensa', 'brand_model' => 'Sony FE 24-70mm f/2.8 GM II', 'status' => 'disetujui'],
                ['type' => 'flash', 'brand_model' => 'Godox V1', 'status' => 'disetujui'],
            ]);
            BankAccount::create($data['rekening'] + ['photographer_id' => $p->id, 'holder_name' => $user->name, 'name_matches_ktp' => true, 'verified_at' => $sekarang]);

            foreach ($data['album'] as $urut => [$judul, $kategori, $lokasi, $bulan, $foto]) {
                $album = $p->albums()->create(['title' => $judul, 'category_id' => Category::where('name', $kategori)->value('id'),
                    'location' => $lokasi, 'taken_month' => $bulan, 'sort' => $urut]);
                foreach ($foto as $i => $nama) {
                    $tujuan = "contoh/{$p->slug}/{$album->id}-{$nama}";
                    if (! Storage::disk('public')->exists($tujuan)) {
                        Storage::disk('public')->put($tujuan, file_get_contents(__DIR__."/foto-contoh/{$nama}"));
                    }
                    $f = $album->photos()->create(['path' => $tujuan, 'sort' => $i]);
                    if ($i === 0) {
                        $album->update(['cover_photo_id' => $f->id]);
                    }
                }
            }
        }

        $this->ulasanContoh();

        // Voucher contoh milik Brian (Pro): satu bisa dipakai, satu persen, satu kuotanya habis (layar C180).
        $brian = Photographer::where('slug', 'brianyudha')->first();
        foreach ([
            ['WISUDAITATS', 'rupiah', 50000, 300000, 20, 0],
            ['LANGGANAN10', 'persen', 10, 0, 50, 0],
            ['PREWED11', 'rupiah', 75000, 0, 10, 10],
        ] as [$kode, $jenis, $nilai, $minimal, $kuota, $terpakai]) {
            Voucher::create(['photographer_id' => $brian->id, 'code' => $kode, 'type' => $jenis, 'value' => $nilai,
                'min_order' => $minimal, 'quota' => $kuota, 'used_count' => $terpakai, 'valid_until' => now()->addMonths(3)->toDateString()]);
        }
    }

    /** Pesanan selesai dan ulasannya, supaya profil dan pencarian punya rating asli (ALUR 3.13). */
    private function ulasanContoh(): void
    {
        $rizal = User::where('phone', '+6281234567890')->firstOrFail();
        $oktavian = User::where('phone', '+6281234567893')->firstOrFail();
        // [slug, pelanggan, jenis foto, tanggal sesi, rating, isi, pujian, balasan]
        $ulasan = [
            ['brianyudha', $rizal, 'Wisuda', '2026-10-18', 5, 'Fotonya natural, arahannya enak.', ['Arahan pose jelas', 'Tepat waktu'], 'Terima kasih Rizal, sukses selalu!'],
            ['brianyudha', $oktavian, 'Prewedding', '2026-09-20', 5, 'Hasil prewedding bagus sekali, cahaya sorenya pas.', ['Hasil bagus'], null],
            ['brianyudha', $rizal, 'Keluarga', '2026-08-09', 4, 'Hasil bagus, milih fotonya agak lama karena bagus semua.', ['Hasil bagus'], null],
            ['brianyudha', $oktavian, 'Pernikahan', '2026-07-12', 5, 'Datang lebih awal dan tidak mengganggu acara.', ['Tepat waktu', 'Ramah'], 'Senang bisa memotret hari bahagia kalian.'],
            ['brianyudha', $rizal, 'Keluarga', '2026-06-14', 5, 'Anak-anak jadi tidak takut kamera. Seru!', ['Ramah'], 'Senang bisa memotret keluarga Rizal!'],
            ['chandratri', $rizal, 'Ulang tahun', '2026-09-27', 5, 'Momen tiup lilin dapat semua.', ['Hasil bagus'], null],
            ['chandratri', $oktavian, 'Event dan dokumentasi', '2026-08-22', 5, 'Cepat dan tidak mengganggu acara.', ['Tepat waktu'], 'Terima kasih sudah percaya.'],
            ['chandratri', $rizal, 'Keluarga', '2026-07-05', 4, 'Hasilnya hangat, pengiriman foto agak lama.', [], null],
            ['alfidprawira', $oktavian, 'Keluarga', '2026-10-04', 5, 'Sabar sekali dengan anak kecil.', ['Ramah'], null],
            ['alfidprawira', $rizal, 'Ulang tahun', '2026-09-13', 4, 'Bagus, tinggal tambah variasi pose.', [], null],
        ];
        $fotoUlasan = [1 => ['pre-04.jpg', 'pre-07.jpg'], 4 => ['kel-05.jpg'], 5 => ['sesi-11.jpg']]; // hanya ulasan yang acaranya cocok dengan fotonya
        foreach ($ulasan as $i => [$slug, $pelanggan, $jenis, $tanggal, $bintang, $isi, $pujian, $balasan]) {
            $p = Photographer::where('slug', $slug)->firstOrFail();
            $tipe = PhotoType::where('name', $jenis)->firstOrFail();
            $paket = $p->packages()->where('category_id', $tipe->category_id)->firstOrFail();
            $komisi = app(\App\Services\LayananPesanan::class)->komisi($p, (int) $paket->price);
            $order = Order::create([
                'code' => sprintf('P-%s-%04d', date('ym', strtotime($tanggal)), 100 + $i),
                'customer_id' => $pelanggan->id, 'photographer_id' => $p->id, 'photo_type_id' => $tipe->id, 'category_id' => $tipe->category_id,
                'package_id' => $paket->id, 'package_name' => $paket->name, 'package_note' => $paket->note, 'package_price' => $paket->price,
                'event_date' => $tanggal, 'start_time' => '09:00', 'duration_hours' => $paket->duration_hours,
                'end_time' => sprintf('%02d:00', 9 + $paket->duration_hours),
                'location_text' => 'Surabaya', 'lat' => -7.2575, 'lng' => 112.7521,
                'total' => $paket->price, 'edit_quota' => $paket->edit_count,
                'commission_rate' => $komisi['rate'], 'commission_amount' => $komisi['amount'], 'photographer_net' => $paket->price - $komisi['amount'],
                'status' => 'selesai', 'confirmed_at' => $tanggal, 'session_done_at' => $tanggal, 'accepted_at' => $tanggal,
            ]);
            $r = Review::create([
                'order_id' => $order->id, 'customer_id' => $pelanggan->id, 'photographer_id' => $p->id, 'rating' => $bintang, 'body' => $isi,
                'compliments' => $pujian, 'reply' => $balasan, 'replied_at' => $balasan ? $tanggal : null,
                'editable_until' => date('Y-m-d', strtotime($tanggal.' +14 days')),
                'created_at' => date('Y-m-d H:i:s', strtotime($tanggal.' +5 days')),
            ]);
            // Sebagian ulasan berfoto, untuk filter "Dengan foto" di tab Ulasan.
            foreach ($fotoUlasan[$i] ?? [] as $nama) {
                $tujuan = "ulasan/{$r->id}-{$nama}";
                if (! Storage::disk('public')->exists($tujuan)) {
                    Storage::disk('public')->put($tujuan, file_get_contents(__DIR__."/foto-contoh/{$nama}"));
                }
                $r->photos()->create(['path' => $tujuan]);
            }
        }

        // Banner Beranda (Tahap 1 dari seeder; halaman admin untuk mengelolanya Tahap 4).
        $wisuda = Category::where('name', 'Wisuda')->value('id');
        foreach ([
            ['Akhir pekan, jadwal cepat penuh.', 'Cek yang masih kosong.', 'banner-acara-ramai.jpg', 'akhir_pekan', null, 'Cek tanggal'],
            ['Musim wisuda, pesan lebih awal.', 'Fotografer wisuda di kotamu.', 'banner-kenal-1.jpg', 'kategori', (string) $wisuda, 'Lihat fotografer'],
            ['Uangmu aman sampai foto diterima.', 'Batal? Uang kembali sesuai aturan.', 'banner-kenal-3.jpg', 'hasil', null, 'Cari fotografer'],
        ] as $urut => [$judul, $isi, $gambar, $aksi, $nilai, $tombol]) {
            $tujuan = "banner/{$gambar}";
            if (! Storage::disk('public')->exists($tujuan)) {
                Storage::disk('public')->put($tujuan, file_get_contents(__DIR__."/foto-contoh/{$gambar}"));
            }
            HomeBanner::create(['title' => $judul, 'body' => $isi, 'image_path' => $tujuan, 'action' => $aksi, 'action_value' => $nilai,
                'button_label' => $tombol, 'sort' => $urut]);
        }

        // Rating dan jumlah ulasan dihitung ulang dari ulasan yang ada, supaya sama dengan yang tampil di profil.
        foreach (Photographer::all() as $p) {
            $r = Review::where('photographer_id', $p->id)->where('is_hidden', false);
            $p->update(['rating_avg' => round((float) $r->avg('rating'), 2), 'rating_count' => $r->count()]);
        }
    }
}
