<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Photographer;
use App\Services\LayananCari;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/** Fotografer favorit dan pencarian terakhir (API.md bagian 2: /me/favorites, /me/search-history). */
class FavoritController extends Controller
{
    public function __construct(private LayananCari $cari) {}

    public function index(Request $request): JsonResponse
    {
        $daftar = $request->user()->favorites()->with('activePackages.category', 'albums.photos')->latest('favorites.created_at')->get();
        $ids = $daftar->pluck('id')->all();

        return response()->json(['data' => $daftar->map(function ($p) use ($ids) {
            $k = $this->cari->kartu($p, null, [], [], $ids);
            unset($k['_skor']);

            return $k;
        })->values()]);
    }

    public function simpan(Request $request): JsonResponse
    {
        $data = $request->validate(['photographer_id' => ['required', 'integer']]);
        $p = $this->cari->dasar()->findOrFail($data['photographer_id']);
        $request->user()->favorites()->syncWithoutDetaching([$p->id]);

        return response()->json(['data' => ['photographer_id' => $p->id, 'is_favorite' => true]], 201);
    }

    public function hapus(Request $request, Photographer $photographer): JsonResponse
    {
        $request->user()->favorites()->detach($photographer->id);

        return response()->json(['data' => ['photographer_id' => $photographer->id, 'is_favorite' => false]]);
    }

    public function riwayat(Request $request): JsonResponse
    {
        $daftar = $request->user()->searchHistory()->with('city:id,name')->latest('id')->limit(10)->get();

        return response()->json(['data' => $daftar->map(fn ($r) => [
            'id' => $r->id,
            'query' => $r->query,
            'category_id' => $r->category_id,
            'city_id' => $r->city_id,
            'city' => $r->city?->name,
            'event_date' => $r->event_date?->toDateString(),
        ])]);
    }

    public function hapusRiwayat(Request $request, ?int $id = null): JsonResponse
    {
        $q = $request->user()->searchHistory();
        $id ? $q->whereKey($id)->delete() : $q->delete();

        return response()->json(['data' => ['deleted' => true]]);
    }

    /** POST /availability-alerts: Kabari saya kalau ada fotografer kosong (API.md bagian 3). Kirim ulang tidak membuat dobel. */
    public function kabari(Request $request): JsonResponse
    {
        $d = $request->validate([
            'category_id' => ['nullable', 'integer', 'exists:categories,id'],
            'city_id' => ['required', 'integer', 'exists:cities,id'],
            'date' => ['required', 'date_format:Y-m-d', 'after:today'],
        ], ['date.after' => 'Pilih tanggal mulai besok.']);
        DB::table('availability_alerts')->updateOrInsert(
            ['user_id' => $request->user()->id, 'category_id' => $d['category_id'] ?? null, 'city_id' => $d['city_id'], 'event_date' => $d['date']],
            ['notified_at' => null, 'updated_at' => now(), 'created_at' => now()],
        );

        return response()->json(['data' => ['message' => 'Kami kabari lewat notifikasi kalau ada yang kosong.']], 201);
    }
}
