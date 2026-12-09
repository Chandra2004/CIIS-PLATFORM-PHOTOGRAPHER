<?php

namespace App\Services\Otp;

// Satu antarmuka untuk semua penyedia OTP, supaya ganti penyedia cukup lewat .env (RULES 10.7).
interface PengirimOtp
{
    /** @param string $saluran whatsapp atau sms */
    public function kirim(string $nomor, string $kode, string $saluran): void;
}
