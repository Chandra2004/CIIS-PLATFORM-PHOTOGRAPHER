<?php

namespace App\Services\Bayar;

use App\Models\Order;
use App\Models\Payment;

/**
 * Simulasi pembayaran untuk laptop dan uji otomatis, tanpa akun Midtrans. Halaman /bayar-palsu/{id}
 * meniru pilihan hasil Snap (berhasil, gagal, masih diproses) lalu mengirim notifikasi bertanda tangan
 * ke penanganan yang sama dengan webhook Midtrans. Tidak bisa dipakai di produksi.
 */
class GerbangBayarPalsu implements GerbangBayar
{
    public function buat(Payment $bayar, Order $pesanan): array
    {
        return ['token' => null, 'redirect_url' => url('/bayar-palsu/'.$bayar->midtrans_order_id)];
    }

    public function status(string $idTransaksi): ?array
    {
        // Simulasi tidak punya server penyedia: status hanya berubah lewat halaman simulasi.
        return null;
    }

    public function tandaTanganSah(array $n): bool
    {
        return hash_equals(self::tandaTangan($n), (string) ($n['signature_key'] ?? ''));
    }

    public static function tandaTangan(array $n): string
    {
        return hash('sha512', ($n['order_id'] ?? '').($n['status_code'] ?? '').($n['gross_amount'] ?? '').'palsu-'.config('app.key'));
    }
}
