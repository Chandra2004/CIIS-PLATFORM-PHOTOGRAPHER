<?php

namespace App\Services\Bayar;

use App\Models\Order;
use App\Models\Payment;

/**
 * Penyedia pembayaran (ALUR 3.7). Dipilih lewat PAYMENT_DRIVER: palsu untuk simulasi lokal,
 * midtrans untuk Midtrans Core API. Status bayar hanya dipercaya dari notifikasi bertanda tangan atau dari
 * pengecekan langsung ke penyedia (RULES 7.6), tidak pernah dari aplikasi.
 */
interface GerbangBayar
{
    /** Metode Tahap 1, urut seperti layar Pilih metode bayar. */
    public const METODE = ['qris', 'gopay', 'bca', 'bni', 'bri', 'mandiri'];

    /**
     * Buat tagihan untuk satu metode. Balasan: petunjuk bayar yang ditampilkan aplikasi, yaitu
     * transaction_id, qr_url, deeplink, va_number, bank, biller_code, bill_key (yang tidak dipakai bernilai null).
     */
    public function buat(Payment $bayar, Order $pesanan, string $metode): array;

    /** Batalkan tagihan yang belum dibayar (saat pelanggan ganti metode). Gagal membatalkan tidak menghentikan proses. */
    public function batal(string $idTransaksi): void;

    /** Tanyakan status transaksi ke penyedia. Balasan berbentuk sama dengan notifikasi, atau null kalau belum ada. */
    public function status(string $idTransaksi): ?array;

    /** Cek tanda tangan notifikasi: SHA512(order_id + status_code + gross_amount + kunci server). */
    public function tandaTanganSah(array $notifikasi): bool;
}
