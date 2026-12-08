<?php

namespace App\Enums;

// Status pengajuan fotografer (SCHEMA bagian 2, photographers.application_status).
enum StatusPengajuan: string
{
    case Draf = 'draf';
    case Menunggu = 'menunggu';
    case PerluPerbaikan = 'perlu_perbaikan';
    case Disetujui = 'disetujui';
    case DaftarTunggu = 'daftar_tunggu';
    case VerifikasiUlang = 'verifikasi_ulang';
}
