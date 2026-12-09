<?php

use App\Http\Controllers\Api\AkunController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CariController;
use App\Http\Controllers\Api\FavoritController;
use App\Http\Controllers\Api\KatalogController;
use App\Http\Controllers\Api\MitraPaketController;
use App\Http\Controllers\Api\MitraPesananController;
use App\Http\Controllers\Api\PengajuanController;
use App\Http\Controllers\Api\PesananController;
use App\Http\Controllers\Api\WebhookController;
use App\Http\Middleware\PerpanjangToken;
use Illuminate\Support\Facades\Route;

// Alamat dasar https://api.ciis.id/api/v1 (API.md bagian 1).
Route::prefix('v1')->group(function (): void {
    Route::post('auth/otp', [AuthController::class, 'kirimKode'])->name('auth.otp');
    Route::post('auth/verify', [AuthController::class, 'verifikasi'])->name('auth.verify');
    Route::post('auth/google', [AuthController::class, 'google'])->name('auth.google');

    Route::middleware(['auth:sanctum', PerpanjangToken::class])->group(function (): void {
        Route::post('auth/logout', [AuthController::class, 'keluar'])->name('auth.logout');
        Route::get('me', [AkunController::class, 'tampil'])->name('me.show');
        Route::put('me', [AkunController::class, 'ubah'])->name('me.update');

        // Fotografer favorit dan pencarian terakhir (ALUR 3.2, 3.3).
        Route::controller(FavoritController::class)->prefix('me')->name('me.')->group(function (): void {
            Route::get('favorites', 'index')->name('favorites.index');
            Route::post('favorites', 'simpan')->name('favorites.store');
            Route::delete('favorites/{photographer}', 'hapus')->name('favorites.destroy');
            Route::get('search-history', 'riwayat')->name('search-history.index');
            Route::delete('search-history/{id?}', 'hapusRiwayat')->whereNumber('id')->name('search-history.destroy');
        });
        Route::post('availability-alerts', [FavoritController::class, 'kabari'])->middleware('throttle:20,1')->name('availability-alerts.store');

        // Pesan dan bayar (API.md bagian 4, ALUR 3.6 dan 3.7).
        Route::controller(PesananController::class)->group(function (): void {
            Route::get('vouchers/available', 'voucher')->name('vouchers.available');
            Route::post('vouchers/check', 'cekVoucher')->middleware('throttle:20,1')->name('vouchers.check');
            Route::post('orders/quote', 'hitung')->name('orders.quote');
            Route::post('orders', 'simpan')->middleware('throttle:10,1')->name('orders.store');
            Route::get('orders', 'index')->name('orders.index');
            Route::get('orders/{code}', 'tampil')->name('orders.show');
            Route::get('orders/{code}/payment-status', 'statusBayar')->name('orders.payment-status');
            Route::post('orders/{code}/payment', 'gantiMetode')->middleware('throttle:10,1')->name('orders.payment');
            Route::post('orders/{code}/cancel', 'batal')->name('orders.cancel');
        });

        // Pesanan di Ciis Mitra (API.md bagian 8, ALUR 4.5).
        Route::prefix('mitra')->name('mitra.')->controller(MitraPesananController::class)->group(function (): void {
            Route::put('status', 'status')->name('status');
            Route::get('home', 'beranda')->name('home');
            Route::get('orders', 'index')->name('orders.index');
            Route::get('orders/{code}', 'tampil')->name('orders.show');
            Route::post('orders/{code}/confirm', 'setujui')->name('orders.confirm');
            Route::post('orders/{code}/reject', 'tolak')->name('orders.reject');
        });

        // Pengajuan jadi fotografer 3 langkah (ALUR 4.1), lalu data setelah disetujui (ALUR 4.1a).
        Route::prefix('mitra')->name('mitra.')->controller(PengajuanController::class)->group(function (): void {
            Route::get('application', 'tampil')->name('application.show');
            Route::put('application/basics', 'dataDiri')->name('application.basics');
            Route::post('application/identity', 'identitas')->name('application.identity');
            Route::post('application/portfolio', 'portofolio')->name('application.portfolio');
            Route::post('application/submit', 'kirim')->name('application.submit');
            Route::put('bank', 'rekening')->name('bank');
            Route::put('profile', 'tentang')->name('profile');
            Route::post('equipment', 'tambahAlat')->name('equipment.store');
            Route::delete('equipment/{alat}', 'hapusAlat')->name('equipment.destroy');
            Route::post('albums', 'buatAlbum')->name('albums.store');
            Route::post('albums/{album}/photos', 'tambahFoto')->name('albums.photos.store');
            Route::delete('albums/{album}/photos/{foto}', 'hapusFoto')->name('albums.photos.destroy');
        });

        // Paket per kategori (ALUR 4.2).
        Route::prefix('mitra')->name('mitra.')->controller(MitraPaketController::class)->group(function (): void {
            Route::get('packages/price-guide', 'saranHarga')->name('packages.price-guide');
            Route::get('packages', 'index')->name('packages.index');
            Route::post('packages', 'simpan')->name('packages.store');
            Route::put('packages/{paket}', 'ubah')->whereNumber('paket')->name('packages.update');
            Route::delete('packages/{paket}', 'hapus')->whereNumber('paket')->name('packages.destroy');
        });
    });

    // Notifikasi pembayaran dari Midtrans (tanpa token, tanda tangan dicek).
    Route::post('webhooks/midtrans', [WebhookController::class, 'midtrans'])->name('webhooks.midtrans');

    // Katalog untuk formulir: kategori, jenis foto, kota, kecamatan (boleh tanpa token).
    Route::get('catalog', KatalogController::class)->name('catalog');

    // Beranda, pencarian, dan profil fotografer (API.md bagian 3). Boleh tanpa token; kalau ada token, favorit dan riwayat ikut.
    Route::controller(CariController::class)->middleware('throttle:120,1')->group(function (): void {
        Route::get('home', 'beranda')->name('home');
        Route::get('home/popular', 'populer')->name('home.popular');
        Route::get('search/suggest', 'saran')->name('search.suggest');
        Route::get('photographers', 'index')->name('photographers.index');
        Route::get('compare', 'bandingkan')->name('compare');
        Route::get('photographers/{slug}', 'tampil')->name('photographers.show');
        Route::get('photographers/{slug}/availability', 'ketersediaan')->name('photographers.availability');
        Route::get('photographers/{slug}/slots', 'slot')->name('photographers.slots');
        Route::get('photographers/{slug}/reach', 'jangkauan')->name('photographers.reach');
        Route::get('photographers/{slug}/reviews', 'ulasan')->name('photographers.reviews');
        Route::get('photographers/{slug}/alternatives', 'alternatif')->name('photographers.alternatives');
    });
});
