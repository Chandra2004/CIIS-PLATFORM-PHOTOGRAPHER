<?php

namespace App\Services\Bayar;

use App\Models\Order;
use App\Models\Payment;

/**
 * Simulasi pembayaran untuk laptop dan uji otomatis, tanpa akun Midtrans. Petunjuk bayarnya contoh;
 * halaman /bayar-palsu/{id} (simulasi_url) memilih hasil (berhasil, gagal, masih diproses) lalu mengirim notifikasi bertanda tangan
 * ke penanganan yang sama dengan webhook Midtrans. Tidak bisa dipakai di produksi.
 */
class GerbangBayarPalsu implements GerbangBayar
{
    public function buat(Payment $bayar, Order $pesanan, string $metode): array
    {
        $va = in_array($metode, ['bca', 'bni', 'bri'], true);

        return [
            'transaction_id' => 'palsu-'.$bayar->midtrans_order_id,
            'qr_url' => null,
            'deeplink' => null,
            'va_number' => $va ? '8808'.str_pad((string) $bayar->id, 12, '0', STR_PAD_LEFT) : null,
            'bank' => $va ? $metode : null,
            'biller_code' => $metode === 'mandiri' ? '70012' : null,
            'bill_key' => $metode === 'mandiri' ? str_pad((string) $bayar->id, 12, '0', STR_PAD_LEFT) : null,
            'simulasi_url' => url('/bayar-palsu/'.$bayar->midtrans_order_id),
        ];
    }

    public function batal(string $idTransaksi): bool
    {
        return true;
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
