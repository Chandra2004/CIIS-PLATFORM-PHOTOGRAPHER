<?php

namespace App\Services\Bayar;

use App\Exceptions\GalatApi;
use App\Models\Order;
use App\Models\Payment;
use Illuminate\Support\Facades\Http;
use RuntimeException;

/** Midtrans Snap (https://docs.midtrans.com). Selain di produksi, hanya kunci sandbox (diawali SB-) yang diterima. */
class GerbangBayarMidtrans implements GerbangBayar
{
    public function __construct(private string $kunciServer, private bool $produksi = false)
    {
        if ($kunciServer === '') {
            throw new RuntimeException('MIDTRANS_SERVER_KEY belum diisi di .env.');
        }
        if (! $produksi && ! str_starts_with($kunciServer, 'SB-')) {
            throw new RuntimeException('Kunci Midtrans bukan kunci sandbox. Selama pengembangan hanya kunci sandbox (SB-...) yang boleh dipakai.');
        }
    }

    private function snap(): string
    {
        return $this->produksi ? 'https://app.midtrans.com/snap/v1' : 'https://app.sandbox.midtrans.com/snap/v1';
    }

    private function inti(): string
    {
        return $this->produksi ? 'https://api.midtrans.com/v2' : 'https://api.sandbox.midtrans.com/v2';
    }

    public function buat(Payment $bayar, Order $pesanan): array
    {
        $pesanan->loadMissing('customer', 'photographer');
        $sisaMenit = max(1, (int) ceil(now()->diffInSeconds($pesanan->hold_expires_at) / 60));
        $jawaban = Http::withBasicAuth($this->kunciServer, '')->acceptJson()->timeout(15)->post($this->snap().'/transactions', [
            'transaction_details' => ['order_id' => $bayar->midtrans_order_id, 'gross_amount' => (int) $bayar->amount],
            'item_details' => [[
                'id' => $pesanan->code,
                'price' => (int) $bayar->amount,
                'quantity' => 1,
                'name' => mb_substr("{$pesanan->package_name}, {$pesanan->photographer->display_name}", 0, 50),
            ]],
            'customer_details' => [
                'first_name' => $pesanan->customer->name,
                'email' => $pesanan->customer->email,
                'phone' => $pesanan->customer->phone,
            ],
            // Halaman Snap ikut tutup saat jam yang ditahan habis.
            'expiry' => ['unit' => 'minutes', 'duration' => $sisaMenit],
        ]);
        if (! $jawaban->successful()) {
            report(new RuntimeException('Midtrans menolak transaksi: '.$jawaban->body()));
            throw new GalatApi('pembayaran_gagal_dibuat', 'Halaman pembayaran belum bisa dibuka. Coba lagi sebentar lagi.', 502);
        }

        return ['token' => $jawaban->json('token'), 'redirect_url' => $jawaban->json('redirect_url')];
    }

    public function status(string $idTransaksi): ?array
    {
        $jawaban = Http::withBasicAuth($this->kunciServer, '')->acceptJson()->timeout(10)->get($this->inti().'/'.urlencode($idTransaksi).'/status');
        if (! $jawaban->successful() || (string) $jawaban->json('status_code') === '404') {
            return null;
        }

        return $jawaban->json();
    }

    public function tandaTanganSah(array $n): bool
    {
        $harus = hash('sha512', ($n['order_id'] ?? '').($n['status_code'] ?? '').($n['gross_amount'] ?? '').$this->kunciServer);

        return hash_equals($harus, (string) ($n['signature_key'] ?? ''));
    }
}
