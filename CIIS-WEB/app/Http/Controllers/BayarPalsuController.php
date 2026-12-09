<?php

namespace App\Http\Controllers;

use App\Models\Payment;
use App\Services\Bayar\GerbangBayarPalsu;
use App\Services\LayananPesanan;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Inertia\Inertia;
use Inertia\Response;

/**
 * Halaman simulasi pembayaran (PAYMENT_DRIVER=palsu) untuk laptop sebelum kunci sandbox Midtrans dipasang.
 * Memilih hasil pembayaran lalu mengirim notifikasi bertanda tangan ke penanganan yang sama dengan webhook.
 */
class BayarPalsuController extends Controller
{
    private function bayar(string $id): Payment
    {
        abort_if(app()->isProduction() || config('ciis.pembayaran.driver') !== 'palsu', 404);

        return Payment::where('midtrans_order_id', $id)->firstOrFail();
    }

    public function tampil(string $id): Response
    {
        $b = $this->bayar($id);
        $o = $b->order()->with('photographer')->first();

        return Inertia::render('BayarPalsu', [
            'id' => $b->midtrans_order_id,
            'nominal' => (int) $b->amount,
            // Status awal pembayaran memang pending; "sedang diproses" baru tampil setelah ada kabar dari simulasi.
            'status' => $b->status === 'pending' && ! isset($b->raw['notifikasi']) ? 'baru' : $b->status,
            'statusPesanan' => $o->status->label(),
            'batas' => $o->hold_expires_at?->toIso8601String(),
            'barang' => "{$o->package_name}, {$o->photographer->display_name}",
        ]);
    }

    public function kirim(Request $request, string $id, LayananPesanan $pesanan): RedirectResponse
    {
        $b = $this->bayar($id);
        $d = $request->validate(['hasil' => ['required', 'in:berhasil,gagal,diproses,kedaluwarsa'], 'metode' => ['nullable', 'string', 'max:30']]);
        [$kode, $status] = match ($d['hasil']) {
            'berhasil' => ['200', 'settlement'],
            'diproses' => ['201', 'pending'],
            'kedaluwarsa' => ['407', 'expire'],
            default => ['202', 'deny'],
        };
        $n = [
            'order_id' => $b->midtrans_order_id, 'status_code' => $kode, 'gross_amount' => number_format((int) $b->amount, 2, '.', ''),
            'transaction_status' => $status, 'payment_type' => $d['metode'] ?? 'qris', 'fraud_status' => 'accept',
        ];
        $n['signature_key'] = GerbangBayarPalsu::tandaTangan($n);
        $pesanan->terimaNotifikasi($n);

        return back();
    }
}
