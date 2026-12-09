<?php

namespace App\Services\Otp;

use Illuminate\Support\Facades\Log;

// Selama pengembangan: kode dicetak ke storage/logs/laravel.log, tidak ada pesan yang benar-benar dikirim.
class PengirimOtpLog implements PengirimOtp
{
    public function kirim(string $nomor, string $kode, string $saluran): void
    {
        Log::info("Kode OTP Ciis untuk {$nomor} lewat {$saluran}: {$kode}");
    }
}
