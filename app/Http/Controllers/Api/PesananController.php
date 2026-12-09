<?php

namespace App\Http\Controllers\Api;

use App\Enums\StatusPesanan as S;
use App\Http\Controllers\Controller;
use App\Http\Resources\PesananResource;
use App\Models\Order;
use App\Services\LayananCari;
use App\Services\LayananPesanan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Pesanan dan pembayaran untuk pelanggan (API.md bagian 4). */
class PesananController extends Controller
{
    public function __construct(private LayananPesanan $pesanan, private LayananCari $cari) {}

    private function isian(Request $request, bool $lengkap = false): array
    {
        return $request->validate([
            'photographer_id' => ['required', 'integer'],
            'package_id' => ['required', 'integer'],
            'date' => ['required', 'date_format:Y-m-d'],
            'start_time' => ['required', 'date_format:H:i'],
            'voucher_code' => ['nullable', 'string', 'max:30'],
            ...($lengkap ? [
                'location_text' => ['required', 'string', 'min:3', 'max:255'],
                'lat' => ['nullable', 'numeric', 'between:-90,90', 'required_with:lng'],
                'lng' => ['nullable', 'numeric', 'between:-180,180', 'required_with:lat'],
                'note' => ['nullable', 'string', 'max:500'],
                'portfolio_allowed' => ['nullable', 'boolean'],
                'payment_method' => ['nullable', 'string', 'max:20'],
            ] : []),
        ], [
            'package_id.required' => 'Pilih paket dulu.',
            'start_time.required' => 'Pilih jam mulai dulu.',
            'location_text.required' => 'Isi lokasi acara.',
            'location_text.min' => 'Lokasi acara terlalu pendek.',
        ]);
    }

    /** POST /orders/quote: rincian sebelum bayar. */
    public function hitung(Request $request): JsonResponse
    {
        $h = $this->pesanan->hitung($request->user(), $this->isian($request));

        return response()->json(['data' => [
            'photographer' => ['id' => $h['photographer']->id, 'name' => $h['photographer']->display_name, 'booking_mode' => $h['photographer']->booking_mode],
            'package' => $h['package']->data() + ['category' => $h['package']->category?->name],
            'date' => $h['date']->toDateString(),
            'start_time' => $h['start_time'],
            'end_time' => $h['end_time'],
            'duration' => $h['duration'],
            'package_price' => $h['package_price'],
            'voucher' => $h['voucher'] ? ['code' => $h['voucher']->code, 'label' => $h['voucher']->label()] : null,
            'discount' => $h['discount'],
            'service_fee' => 0,
            'total' => $h['total'],
            'cancel_rule' => $this->pesanan->aturanBatal($h['date']),
            'last_payment_method' => $request->user()->last_payment_method,
            'edit_quota' => $h['edit_quota'],
        ]]);
    }

    /** POST /orders: buat pesanan, tahan jam 15 menit, balas petunjuk bayar. */
    public function simpan(Request $request): JsonResponse
    {
        $pesanan = $this->pesanan->buat($request->user(), $this->isian($request, lengkap: true));

        return response()->json(['data' => ['order' => new PesananResource($pesanan), 'payment' => PesananResource::bayar($pesanan->pembayaranTerakhir())]], 201);
    }

    /** POST /orders/{code}/payment: ganti metode bayar selama Menunggu pembayaran. */
    public function gantiMetode(Request $request, string $code): JsonResponse
    {
        $request->validate(['payment_method' => ['required', 'string', 'max:20']]);
        $pesanan = $this->pesanan->gantiMetode($this->milik($request, $code), $request->string('payment_method')->value());

        return response()->json(['data' => ['order' => new PesananResource($pesanan), 'payment' => PesananResource::bayar($pesanan->pembayaranTerakhir())]]);
    }

    /** GET /orders?tab=aktif|selesai */
    public function index(Request $request): JsonResponse
    {
        $tab = $request->query('tab', 'aktif');
        $aktif = [S::MenungguPembayaran, S::MenungguKonfirmasi, S::Terjadwal, S::MenungguFoto, S::PilihFoto, S::SedangDiedit, S::FotoSiap, S::DalamKeluhan];
        $daftar = Order::where('customer_id', $request->user()->id)
            ->whereIn('status', $tab === 'selesai' ? [S::Selesai, S::Dibatalkan, S::Kedaluwarsa] : $aktif)
            ->orderBy($tab === 'selesai' ? 'updated_at' : 'event_date', $tab === 'selesai' ? 'desc' : 'asc')
            ->paginate(20);

        return response()->json([
            'data' => PesananResource::collection($daftar->items()),
            'meta' => ['current_page' => $daftar->currentPage(), 'last_page' => $daftar->lastPage(), 'total' => $daftar->total()],
        ]);
    }

    public function tampil(Request $request, string $code): JsonResponse
    {
        return response()->json(['data' => new PesananResource($this->milik($request, $code))]);
    }

    /** GET /orders/{code}/payment-status: cek ke penyedia pembayaran, lalu balas status terbaru. */
    public function statusBayar(Request $request, string $code): JsonResponse
    {
        return response()->json(['data' => new PesananResource($this->pesanan->sinkronkan($this->milik($request, $code)))]);
    }

    /** POST /orders/{code}/cancel: Tahap 1 hanya untuk pesanan yang belum dibayar. */
    public function batal(Request $request, string $code): JsonResponse
    {
        return response()->json(['data' => new PesananResource($this->pesanan->batalkanBelumBayar($this->milik($request, $code), $request->user()))]);
    }

    /** GET /vouchers/available?photographer_id=&package_id= */
    public function voucher(Request $request): JsonResponse
    {
        [$p, $harga] = $this->paket($request);

        return response()->json(['data' => $this->pesanan->daftarVoucher($request->user(), $p, $harga)]);
    }

    /** POST /vouchers/check */
    public function cekVoucher(Request $request): JsonResponse
    {
        $d = $request->validate(['code' => ['required', 'string', 'max:30']], ['code.required' => 'Masukkan kode voucher.']);
        [$p, $harga] = $this->paket($request);
        $v = $this->pesanan->periksaVoucher($request->user(), $p, $d['code'], $harga);

        return response()->json(['data' => ['code' => $v->code, 'label' => $v->label(), 'discount' => $v->potongan($harga)]]);
    }

    /** Fotografer dan harga paket yang dipilih; minimal pesanan voucher dibandingkan dengan harga paket (RULES 2). */
    private function paket(Request $request): array
    {
        $d = $request->validate(['photographer_id' => ['required', 'integer'], 'package_id' => ['required', 'integer']]);
        $p = $this->cari->dasar()->findOrFail($d['photographer_id']);

        return [$p, (int) $p->activePackages()->findOrFail($d['package_id'])->price];
    }

    private function milik(Request $request, string $code): Order
    {
        return Order::where('code', $code)->where('customer_id', $request->user()->id)->firstOrFail();
    }
}
