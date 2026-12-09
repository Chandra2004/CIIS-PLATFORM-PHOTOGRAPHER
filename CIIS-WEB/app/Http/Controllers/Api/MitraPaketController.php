<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Category;
use App\Models\Package;
use App\Models\Photographer;
use App\Services\LayananPaket;
use App\Services\LayananPengajuan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Paket per kategori di Ciis Mitra (API.md bagian 8, ALUR 4.2). */
class MitraPaketController extends Controller
{
    public function __construct(private LayananPaket $paket, private LayananPengajuan $pengajuan) {}

    /** GET /mitra/packages: paket dikelompokkan per kategori yang dilayani. */
    public function index(Request $request): JsonResponse
    {
        $p = $this->fotografer($request);
        $kategori = Category::whereIn('id', $p->services()->join('photo_types', 'photo_types.id', '=', 'photographer_services.photo_type_id')->pluck('photo_types.category_id'))
            ->orderBy('sort')->get();
        $paket = $p->packages()->get()->groupBy('category_id');

        return response()->json(['data' => $kategori->map(fn (Category $k) => [
            'category_id' => $k->id,
            'category' => $k->name,
            'min_duration_hours' => (int) $k->min_duration_hours,
            'packages' => ($paket[$k->id] ?? collect())->map(fn (Package $x) => $x->data())->values(),
        ])->values()]);
    }

    public function simpan(Request $request): JsonResponse
    {
        $p = $this->fotografer($request);

        return response()->json(['data' => $this->paket->simpan($p, $this->isian($request))->data()], 201);
    }

    public function ubah(Request $request, int $paket): JsonResponse
    {
        $p = $this->fotografer($request);
        $x = $p->packages()->findOrFail($paket);
        // Sakelar aktif saja, tanpa mengubah isi paket.
        if ($request->keys() === ['is_active']) {
            return response()->json(['data' => $this->paket->aktifkan($p, $x, $request->boolean('is_active'))->data()]);
        }

        return response()->json(['data' => $this->paket->simpan($p, $this->isian($request), $x)->data()]);
    }

    public function hapus(Request $request, int $paket): JsonResponse
    {
        $p = $this->fotografer($request);
        $this->paket->hapus($p->packages()->findOrFail($paket));

        return response()->json(['data' => ['deleted' => true]]);
    }

    /** GET /mitra/packages/price-guide?category_id= */
    public function saranHarga(Request $request): JsonResponse
    {
        $p = $this->fotografer($request);
        $d = $request->validate(['category_id' => ['required', 'exists:categories,id']]);

        return response()->json(['data' => $this->paket->saranHarga($p->load('homeCity'), Category::findOrFail($d['category_id']))]);
    }

    private function isian(Request $request): array
    {
        return $request->validate([
            'category_id' => ['required', 'integer', 'exists:categories,id'],
            'name' => ['required', 'string', 'min:3', 'max:30'],
            'price' => ['required', 'integer', 'min:10000', 'max:100000000'],
            'duration_hours' => ['required', 'integer', 'min:1', 'max:8'],
            'edit_count' => ['required', 'integer', 'min:1', 'max:2000'],
            'note' => ['nullable', 'string', 'max:60'],
            'is_active' => ['sometimes', 'boolean'],
        ], [
            'name.max' => 'Nama paket maksimal 30 karakter.',
            'note.max' => 'Keterangan maksimal 60 karakter.',
            'duration_hours.max' => 'Durasi paling lama 8 jam.',
            'price.min' => 'Harga paket minimal Rp10.000.',
        ]);
    }

    private function fotografer(Request $request): Photographer
    {
        $p = $request->user()->photographer ?? abort(403);
        $this->pengajuan->pastikanDisetujui($p);

        return $p;
    }
}
