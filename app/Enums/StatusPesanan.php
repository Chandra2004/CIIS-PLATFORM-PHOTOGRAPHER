<?php

namespace App\Enums;

// Nilai status pesanan sesuai SCHEMA bagian 8 dan ALUR 6.1. Disimpan sebagai teks biasa, bukan ENUM MySQL.
enum StatusPesanan: string
{
    case MenungguPembayaran = 'menunggu_pembayaran';
    case MenungguKonfirmasi = 'menunggu_konfirmasi';
    case Terjadwal = 'terjadwal';
    case MenungguFoto = 'menunggu_foto';
    case PilihFoto = 'pilih_foto';
    case SedangDiedit = 'sedang_diedit';
    case FotoSiap = 'foto_siap';
    case DalamKeluhan = 'dalam_keluhan';
    case Selesai = 'selesai';
    case Dibatalkan = 'dibatalkan';
    case Kedaluwarsa = 'kedaluwarsa';

    public function label(): string
    {
        return match ($this) {
            self::MenungguPembayaran => 'Menunggu pembayaran',
            self::MenungguKonfirmasi => 'Menunggu konfirmasi',
            self::Terjadwal => 'Terjadwal',
            self::MenungguFoto => 'Menunggu foto',
            self::PilihFoto => 'Pilih foto',
            self::SedangDiedit => 'Sedang diedit',
            self::FotoSiap => 'Foto siap',
            self::DalamKeluhan => 'Dalam keluhan',
            self::Selesai => 'Selesai',
            self::Dibatalkan => 'Dibatalkan',
            self::Kedaluwarsa => 'Kedaluwarsa',
        };
    }
}
