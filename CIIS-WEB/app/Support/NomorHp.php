<?php

namespace App\Support;

// Nomor HP Indonesia disimpan dalam format internasional +62, siap dipakai WhatsApp Cloud API.
final class NomorHp
{
    /** Ubah 0812..., 62812..., +62 812-... menjadi +62812...; null kalau bukan nomor HP Indonesia yang wajar. */
    public static function normalkan(?string $masukan): ?string
    {
        $angka = preg_replace('/\D+/', '', (string) $masukan);
        if (str_starts_with($angka, '62')) {
            $angka = substr($angka, 2);
        } elseif (str_starts_with($angka, '0')) {
            $angka = substr($angka, 1);
        }
        // Nomor seluler Indonesia diawali 8, total 10 sampai 13 angka kalau ditulis dengan 0 di depan.
        if (! preg_match('/^8\d{8,11}$/', $angka)) {
            return null;
        }

        return '+62'.$angka;
    }

    /** +6281234567890 menjadi 0812 3456 7890 untuk ditampilkan. */
    public static function tampil(string $nomor): string
    {
        $lokal = '0'.substr($nomor, 3);

        return trim(implode(' ', str_split($lokal, 4)));
    }
}
