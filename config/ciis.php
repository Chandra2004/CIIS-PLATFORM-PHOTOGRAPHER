<?php

// Pengaturan khusus Ciis. Angka aturan bisnis yang bisa diubah admin ada di tabel settings.
return [
    // log: kode dicetak ke storage/logs (lokal). whatsapp: WhatsApp Cloud API Meta (demo dan produksi).
    'otp_driver' => env('OTP_DRIVER', 'log'),

    // Nomor demo khusus lingkungan demo, format "081234567899:123456,081234567898:654321" (PRD 7.1, RULES 1).
    'nomor_demo' => env('APP_ENV') === 'demo' ? env('DEMO_PHONES', '') : '',

    'otp' => [
        'digit' => 6,
        'berlaku_menit' => 10,
        'kirim_ulang_detik' => 60,
        'maks_per_jam' => 5,
        'salah_maks' => 5,
        'kunci_menit' => 15,
    ],

    'token_berlaku_hari' => 90,

    // Jam kerja untuk fotografer yang belum mengatur jadwal sendiri (ALUR 4.3), berlaku setiap hari.
    'jam_kerja_bawaan' => ['mulai' => '08:00', 'selesai' => '20:00'],

    // Pembayaran (ALUR 3.7, RULES 2 dan 7). palsu: simulasi halaman bayar di laptop, tanpa akun Midtrans.
    // midtrans: Midtrans Core API. Selain di produksi, kunci yang dipakai SELALU sandbox.
    'pembayaran' => [
        'driver' => env('PAYMENT_DRIVER', 'palsu'),
        'midtrans_server_key' => env('MIDTRANS_SERVER_KEY'),
        'midtrans_client_key' => env('MIDTRANS_CLIENT_KEY'),
        'midtrans_produksi' => env('APP_ENV') === 'production' && env('MIDTRANS_IS_PRODUCTION', false),
        'tahan_menit' => 15,
        'maks_menunggu_bayar' => 2,
        'kedaluwarsa_maks_sehari' => 3,
        'jeda_jam' => 24,
        'konfirmasi_manual_jam' => 2,
        // Komisi Ciis dari harga paket setelah voucher fotografer (RULES 106).
        'komisi_gratis_persen' => 5,
        'komisi_pro_persen' => 0,
        'komisi_maks' => 100000,
        // Email "Selesaikan pembayaranmu" dikirim sekian menit sebelum batas bayar (ALUR 3.7).
        'pengingat_bayar_menit' => 5,
    ],

    // Alamat link pribadi fotografer, misalnya https://ciis.id/brianyudha (ALUR 4.4).
    'alamat_publik' => env('CIIS_ALAMAT_PUBLIK', 'https://ciis.id'),
];
