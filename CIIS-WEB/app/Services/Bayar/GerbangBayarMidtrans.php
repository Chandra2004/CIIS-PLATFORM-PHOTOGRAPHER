<?php

namespace App\Services\Bayar;

use App\Exceptions\GalatApi;
use App\Models\Order;
use App\Models\Payment;
use Illuminate\Support\Facades\Http;
use RuntimeException;

/** Midtrans Core API (https://docs.midtrans.com/reference/charge-transactions-1). Selain di produksi, hanya kunci sandbox (diawali SB-) yang diterima. */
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

    private function inti(): string
    {
        return $this->produksi ? 'https://api.midtrans.com/v2' : 'https://api.sandbox.midtrans.com/v2';
    }

    public function buat(Payment $bayar, Order $pesanan, string $metode): array
    {
        $pesanan->loadMissing('customer', 'photographer');
        $sisaMenit = max(1, (int) ceil(now()->diffInSeconds($pesanan->hold_expires_at) / 60));
        $isi = match ($metode) {
            'qris' => ['payment_type' => 'qris', 'qris' => ['acquirer' => 'gopay']],
            'gopay' => ['payment_type' => 'gopay'],
            'mandiri' => ['payment_type' => 'echannel', 'echannel' => ['bill_info1' => 'Pesanan Ciis', 'bill_info2' => $pesanan->code]],
            default => ['payment_type' => 'bank_transfer', 'bank_transfer' => ['bank' => $metode]],
        };
        $jawaban = Http::withBasicAuth($this->kunciServer, '')->acceptJson()->timeout(15)->post($this->inti().'/charge', $isi + [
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
            // Tagihan ikut mati saat jam yang ditahan habis (bawaan VA 24 jam).
            'custom_expiry' => ['expiry_duration' => $sisaMenit, 'unit' => 'minute'],
        ]);
        // Core API membalas HTTP 200 dengan status_code di badan; tagihan sah hanya 201.
        if (! $jawaban->successful() || (string) $jawaban->json('status_code') !== '201') {
            report(new RuntimeException('Midtrans menolak tagihan: '.$jawaban->body()));
            throw new GalatApi('pembayaran_gagal_dibuat', 'Tagihan belum bisa dibuat. Coba lagi sebentar lagi.', 502);
        }
        $aksi = collect($jawaban->json('actions') ?? [])->pluck('url', 'name');

        return [
            'transaction_id' => $jawaban->json('transaction_id'),
            'qr_url' => $aksi['generate-qr-code'] ?? null,
            'deeplink' => $aksi['deeplink-redirect'] ?? null,
            'va_number' => $jawaban->json('va_numbers.0.va_number'),
            'bank' => $jawaban->json('va_numbers.0.bank'),
            'biller_code' => $jawaban->json('biller_code'),
            'bill_key' => $jawaban->json('bill_key'),
        ];
    }

    public function batal(string $idTransaksi): bool
    {
        $jawaban = Http::withBasicAuth($this->kunciServer, '')->acceptJson()->timeout(10)
            // Badan harus kosong: Midtrans membalas 500 untuk badan JSON "[]" yang dikirim post() tanpa data.
            ->withBody('', 'application/json')->post($this->inti().'/'.urlencode($idTransaksi).'/cancel');
        // 412: tagihan sudah tidak bisa diubah (sudah batal atau kedaluwarsa).
        if (in_array((string) $jawaban->json('status_code'), ['200', '412'], true)) {
            return true;
        }
        report(new RuntimeException('Tagihan Midtrans gagal dibatalkan: '.$jawaban->body()));

        return false;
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
