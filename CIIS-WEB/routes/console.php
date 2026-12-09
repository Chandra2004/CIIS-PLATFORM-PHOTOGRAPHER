<?php

use App\Services\LayananPesanan;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

// Pesanan yang waktu bayarnya habis dan konfirmasi manual yang tidak dijawab 2 jam (ALUR 3.7).
// Di laptop jalankan `php artisan schedule:work` di jendela terminal terpisah.
Artisan::command('ciis:bersihkan-pesanan', function (LayananPesanan $pesanan) {
    $hasil = $pesanan->bersihkan();
    $this->info("Kedaluwarsa: {$hasil['kedaluwarsa']}, tidak dikonfirmasi: {$hasil['tidak_dikonfirmasi']}");
})->purpose('Kedaluwarsakan pesanan yang tidak dibayar dan batalkan konfirmasi manual yang lewat 2 jam');

Schedule::command('ciis:bersihkan-pesanan')->everyMinute()->withoutOverlapping();
