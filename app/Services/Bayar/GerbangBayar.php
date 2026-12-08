<?php

namespace App\Services\Bayar;

use App\Models\Order;
use App\Models\Payment;

/**
 * Penyedia halaman pembayaran (ALUR 3.7). Dipilih lewat PAYMENT_DRIVER: palsu untuk simulasi lokal,
 * midtrans untuk Midtrans Snap. Status bayar hanya dipercaya dari notifikasi bertanda tangan atau dari
 * pengecekan langsung ke penyedia (RULES 7.6), tidak pernah dari aplikasi.
 */
interface GerbangBayar
{
    /** Buat transaksi. Balasan: token Snap (kalau ada) dan alamat halaman bayar. */
    public function buat(Payment $bayar, Order $pesanan): array;

    /** Tanyakan status transaksi ke penyedia. Balasan berbentuk sama dengan notifikasi, atau null kalau belum ada. */
    public function status(string $idTransaksi): ?array;

    /** Cek tanda tangan notifikasi: SHA512(order_id + status_code + gross_amount + kunci server). */
    public function tandaTanganSah(array $notifikasi): bool;
}
