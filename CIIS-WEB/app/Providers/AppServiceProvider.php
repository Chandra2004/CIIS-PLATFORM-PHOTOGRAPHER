<?php

namespace App\Providers;

use App\Services\Bayar\GerbangBayar;
use App\Services\Bayar\GerbangBayarMidtrans;
use App\Services\Bayar\GerbangBayarPalsu;
use App\Services\Google\PemeriksaGoogle;
use App\Services\Google\PemeriksaGoogleTokeninfo;
use App\Services\Otp\PengirimOtp;
use App\Services\Otp\PengirimOtpLog;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Penyedia OTP dipilih lewat OTP_DRIVER. WhatsApp Cloud API ditambahkan saat akun Meta siap.
        $this->app->bind(PengirimOtp::class, fn () => match (config('ciis.otp_driver')) {
            default => new PengirimOtpLog,
        });

        $this->app->bind(PemeriksaGoogle::class, fn () => new PemeriksaGoogleTokeninfo(config('services.google.client_ids')));

        // Pembayaran dipilih lewat PAYMENT_DRIVER. Simulasi tidak pernah aktif di produksi.
        $this->app->bind(GerbangBayar::class, function () {
            $c = config('ciis.pembayaran');
            if ($c['driver'] === 'midtrans' || app()->isProduction()) {
                return new GerbangBayarMidtrans((string) $c['midtrans_server_key'], (bool) $c['midtrans_produksi']);
            }

            return new GerbangBayarPalsu;
        });
    }

    public function boot(): void
    {
        //
    }
}
