<?php

namespace App\Http\Controllers\Api;

use App\Enums\StatusPengajuan;
use App\Enums\StatusPesanan as S;
use App\Exceptions\GalatApi;
use App\Http\Controllers\Controller;
use App\Http\Resources\PesananResource;
use App\Models\Order;
use App\Models\Photographer;
use App\Services\LayananPengajuan;
use App\Services\LayananPesanan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Pesanan di Ciis Mitra: sakelar Online, beranda Pesanan, pesanan masuk, setujui dan tolak (API.md bagian 8, ALUR 4.5). */
class MitraPesananController extends Controller
{
    public const ALASAN_TOLAK = ['Jadwal bentrok', 'Lokasi terlalu jauh', 'Jenis foto di luar keahlian', 'Lainnya'];

    public function __construct(private LayananPesanan $pesanan) {}

    /** Endpoint pesanan hanya untuk fotografer yang sudah disetujui. */
    private function fotografer(Request $request): Photographer
    {
        $p = $request->user()->photographer;
        if (! $p || $p->application_status !== StatusPengajuan::Disetujui) {
            throw new GalatApi('bukan_mitra_aktif', 'Halaman ini untuk fotografer yang sudah disetujui.', 403);
        }

        return $p;
    }

    /** PUT /mitra/status: Online tampil di pencarian, Offline tidak. Pesanan terjadwal tetap jalan. */
    public function status(Request $request): JsonResponse
    {
        $p = $this->fotografer($request);
        $d = $request->validate([
            'is_online' => ['required', 'boolean'],
            'auto_reply_offline_on' => ['sometimes', 'boolean'],
            'auto_reply_offline' => ['sometimes', 'string', 'min:1', 'max:300'],
        ]);
        // Online baru bisa setelah ada paket aktif dan rekening terverifikasi (ALUR 4.1a).
        if ($d['is_online'] && ($kurang = app(LayananPengajuan::class)->kurangUntukTampil($p)) !== []) {
            throw new GalatApi('data_belum_lengkap', 'Lengkapi dulu: '.implode(' dan ', $kurang).'.', 422, ['missing' => $kurang]);
        }
        $p->update($d);

        return response()->json(['data' => ['is_online' => (bool) $p->is_online] + $this->pesanOtomatis($p)]);
    }

    /** @return array{auto_reply_offline_on: bool, auto_reply_offline: string} */
    private function pesanOtomatis(Photographer $p): array
    {
        $p->refresh();

        return ['auto_reply_offline_on' => (bool) $p->auto_reply_offline_on, 'auto_reply_offline' => (string) $p->auto_reply_offline];
    }

    /** GET /mitra/home: sakelar, sesi berikutnya, ringkasan minggu, pesanan baru, dan pesanan yang perlu dijawab. */
    public function beranda(Request $request): JsonResponse
    {
        $p = $this->fotografer($request);
        $q = fn () => Order::where('photographer_id', $p->id);
        $berikutnya = $q()->where('status', S::Terjadwal)->where('event_date', '>=', today())
            ->orderBy('event_date')->orderBy('start_time')->first();

        return response()->json(['data' => [
            'is_online' => (bool) $p->is_online,
            ...$this->pesanOtomatis($p),
            'next_session' => $berikutnya ? (new PesananResource($berikutnya))->untukMitra() : null,
            'stats' => [
                'sessions_this_week' => $q()->whereIn('status', [S::Terjadwal, S::MenungguFoto, S::Selesai])
                    ->whereBetween('event_date', [today()->startOfWeek(), today()->endOfWeek()])->count(),
                'need_photos' => $q()->where('status', S::MenungguFoto)->count(),
                'new_chats' => 0, // diisi setelah fitur chat (Tahap 2)
            ],
            'awaiting' => PesananResource::collection($q()->where('status', S::MenungguKonfirmasi)->where('hold_expires_at', '>', now())
                ->orderBy('hold_expires_at')->get())->map->untukMitra(),
            'new_orders' => PesananResource::collection($q()->whereIn('status', [S::MenungguKonfirmasi, S::Terjadwal])
                ->where('updated_at', '>=', now()->subDays(7))->latest('updated_at')->limit(5)->get())->map->untukMitra(),
        ]]);
    }

    /** GET /mitra/orders?tab=baru|aktif|selesai */
    public function index(Request $request): JsonResponse
    {
        $p = $this->fotografer($request);
        $status = match ($request->query('tab', 'aktif')) {
            'baru' => [S::MenungguKonfirmasi],
            'selesai' => [S::Selesai, S::Dibatalkan],
            default => [S::Terjadwal, S::MenungguFoto, S::PilihFoto, S::SedangDiedit, S::FotoSiap, S::DalamKeluhan],
        };
        $daftar = Order::where('photographer_id', $p->id)->whereIn('status', $status)->orderBy('event_date')->orderBy('start_time')->paginate(20);

        return response()->json([
            'data' => collect($daftar->items())->map(fn ($o) => (new PesananResource($o))->untukMitra()),
            'meta' => ['current_page' => $daftar->currentPage(), 'last_page' => $daftar->lastPage(), 'total' => $daftar->total()],
        ]);
    }

    public function tampil(Request $request, string $code): JsonResponse
    {
        return response()->json(['data' => (new PesananResource($this->milik($request, $code)))->untukMitra(), 'meta' => ['reject_reasons' => self::ALASAN_TOLAK]]);
    }

    /** POST /mitra/orders/{code}/confirm */
    public function setujui(Request $request, string $code): JsonResponse
    {
        $o = $this->pesanan->setujui($this->milik($request, $code), $this->fotografer($request));

        return response()->json(['data' => (new PesananResource($o->fresh()))->untukMitra()]);
    }

    /** POST /mitra/orders/{code}/reject: uang pelanggan kembali penuh. */
    public function tolak(Request $request, string $code): JsonResponse
    {
        $d = $request->validate(['reason' => ['required', 'string', 'max:100']], ['reason.required' => 'Pilih alasan penolakan.']);
        $o = $this->pesanan->tolak($this->milik($request, $code), $this->fotografer($request), $d['reason']);

        return response()->json(['data' => (new PesananResource($o->fresh()))->untukMitra()]);
    }

    private function milik(Request $request, string $code): Order
    {
        $p = $this->fotografer($request);

        // Pesanan yang belum dibayar tidak terlihat oleh fotografer.
        return Order::where('code', $code)->where('photographer_id', $p->id)->where('status', '!=', S::MenungguPembayaran)
            ->where('status', '!=', S::Kedaluwarsa)->firstOrFail();
    }
}
