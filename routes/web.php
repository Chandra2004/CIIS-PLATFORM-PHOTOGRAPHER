<?php

use App\Http\Controllers\Admin\AdminController;
use App\Http\Controllers\Admin\BerandaController;
use App\Http\Controllers\Admin\MasukController;
use App\Http\Controllers\Admin\PaketController;
use App\Http\Controllers\Admin\UndanganController;
use App\Http\Controllers\Admin\VerifikasiController;
use App\Http\Controllers\BayarPalsuController;
use Illuminate\Support\Facades\Route;

// Halaman web (website pemasaran, web Mitra, website admin) dibuat dengan Inertia SPA + Vue.
// Blade hanya untuk halaman akar Inertia, template email, dan template PDF.
// Website admin sementara di /admin; saat rilis dipindah ke subdomain admin.ciis.id.

Route::prefix('admin')->name('admin.')->group(function (): void {
    Route::controller(MasukController::class)->group(function (): void {
        Route::get('masuk', 'form')->name('masuk');
        Route::post('masuk', 'password')->middleware('throttle:10,1')->name('masuk.password');
        Route::get('kode', 'formKode')->name('kode');
        Route::post('kode', 'kode')->middleware('throttle:10,1')->name('kode.cek');
        Route::get('pasang-verifikasi', 'formPasang')->name('pasang');
        Route::post('pasang-verifikasi', 'pasang')->middleware('throttle:10,1')->name('pasang.aktifkan');
        Route::get('kode-cadangan', 'cadangan')->name('cadangan');
        Route::post('kode-cadangan', 'sudahDisimpan')->name('cadangan.simpan');
    });

    // Bergabung jadi admin lewat undangan (ALUR 5.6).
    Route::controller(UndanganController::class)->group(function (): void {
        Route::get('undangan/{token}', 'tampil')->name('undangan');
        Route::get('undangan/{token}/password', 'formPassword')->name('undangan.password');
        Route::post('undangan/{token}/password', 'simpanPassword')->middleware('throttle:10,1')->name('undangan.simpan');
    });

    Route::middleware('admin')->group(function (): void {
        Route::get('/', BerandaController::class)->name('beranda');
        Route::post('keluar', [MasukController::class, 'keluar'])->name('keluar');

        Route::middleware('admin:admin')->controller(AdminController::class)->group(function (): void {
            Route::get('admin', 'index')->name('admin.index');
            Route::post('admin', 'undang')->middleware('throttle:20,1')->name('admin.undang');
            Route::post('admin/{admin}/undang-ulang', 'undangUlang')->name('admin.undang-ulang');
            Route::put('admin/{admin}/peran', 'ubahPeran')->name('admin.peran');
        });

        Route::middleware('admin:verifikasi')->controller(VerifikasiController::class)->group(function (): void {
            Route::get('verifikasi', 'index')->name('verifikasi.index');
            Route::post('verifikasi/setujui-massal', 'setujuiMassal')->name('verifikasi.setujui-massal');
            Route::get('verifikasi/{photographer}', 'show')->name('verifikasi.show');
            Route::get('verifikasi/{photographer}/berkas/{jenis}', 'berkas')->name('berkas');
            Route::post('verifikasi/{photographer}/setujui', 'setujui')->name('verifikasi.setujui');
            Route::post('verifikasi/{photographer}/tolak', 'tolak')->name('verifikasi.tolak');
        });

        Route::middleware('admin:verifikasi')->controller(PaketController::class)->group(function (): void {
            Route::get('paket', 'index')->name('paket.index');
            Route::post('paket/{package}/wajar', 'wajar')->name('paket.wajar');
            Route::post('paket/{package}/minta-ubah', 'mintaUbah')->name('paket.minta-ubah');
        });
    });
});

// Simulasi halaman pembayaran (hanya PAYMENT_DRIVER=palsu, tidak pernah di produksi).
Route::get('bayar-palsu/{id}', [BayarPalsuController::class, 'tampil'])->name('bayar-palsu.tampil');
Route::post('bayar-palsu/{id}', [BayarPalsuController::class, 'kirim'])->middleware('throttle:30,1')->name('bayar-palsu.kirim');
