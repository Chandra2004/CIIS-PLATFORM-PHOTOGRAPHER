<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Announcement;
use App\Models\Category;
use App\Models\City;
use App\Models\HomeBanner;
use App\Models\Photographer;
use App\Models\PhotoType;
use App\Models\Review;
use App\Models\User;
use App\Services\LayananCari;
use App\Services\LayananJadwal;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;

/** Beranda, pencarian, dan profil fotografer (API.md bagian 3). Boleh tanpa token; token dipakai kalau ada. */
class CariController extends Controller
{
    public function __construct(private LayananCari $cari, private LayananJadwal $jadwal) {}

    /** GET /home: pengumuman, fotografer populer, terakhir dilihat (ALUR 3.1). */
    public function beranda(Request $request): JsonResponse
    {
        $pengguna = $this->pengguna($request);
        $favorit = $pengguna ? $pengguna->favorites()->pluck('photographers.id')->all() : [];

        $populer = $this->populerHalaman(1, $favorit);

        $terakhir = $pengguna
            ? $pengguna->recentViews()->with('photographer.activePackages.category', 'photographer.albums.photos')->latest('viewed_at')->limit(10)->get()
                ->pluck('photographer')->filter()->unique('id')->take(6)
                ->map(fn ($p) => $this->tanpaSkor($this->cari->kartu($p, null, [], [], $favorit)))->values()
            : collect();

        $kota = $request->integer('city_id') ?: null;
        $publik = Storage::disk('public');
        $banner = HomeBanner::tampil($kota)->limit(5)->get()->map(fn (HomeBanner $b) => [
            'id' => $b->id, 'title' => $b->title, 'body' => $b->body, 'image_url' => $publik->url($b->image_path),
            'action' => $b->action, 'action_value' => $b->action_value, 'button_label' => $b->button_label,
        ]);

        $pengumuman = Announcement::whereIn('target_app', ['ciis', 'semua'])->whereNotNull('published_at')->where('published_at', '<=', now())
            ->latest('published_at')->first(['id', 'title', 'body', 'published_at']);

        return response()->json(['data' => [
            'banners' => $banner,
            'for_you' => $pengguna ? $this->sesuaiPencarian($pengguna, $favorit) : null,
            'announcement' => $pengumuman,
            'popular' => $populer['data'],
            'popular_next_page' => $populer['next_page'],
            'weekend_free' => $this->kosongAkhirPekan($favorit),
            'recently_viewed' => $terakhir,
            'upcoming_order' => null, // diisi setelah fitur pesanan (Tahap 1d)
            'popular_searches' => $this->cari->populer(),
        ]]);
    }

    /** Sesuai pencarianmu: fotografer di kategori dan kota pencarian terakhir yang punya kategori. */
    private function sesuaiPencarian(User $pengguna, array $favorit): ?array
    {
        $terakhir = $pengguna->searchHistory()->whereNotNull('category_id')->latest('id')->first();
        if (! $terakhir) {
            return null;
        }
        $kartu = $this->cari->dasar()->with(['activePackages.category', 'albums.photos'])
            ->whereHas('cities', fn ($q) => $q->whereKey($terakhir->city_id))
            ->whereHas('activePackages', fn ($q) => $q->where('category_id', $terakhir->category_id))
            ->orderByDesc('rating_avg')->limit(6)->get()
            ->map(fn ($p) => $this->tanpaSkor($this->cari->kartu($p, null, ['_kategori' => [$terakhir->category_id]], [], $favorit)))->values();
        if ($kartu->isEmpty()) {
            return null;
        }

        return [
            'label' => Category::whereKey($terakhir->category_id)->value('name').' di '.City::whereKey($terakhir->city_id)->value('name'),
            'category_id' => $terakhir->category_id, 'city_id' => $terakhir->city_id, 'photographers' => $kartu,
        ];
    }

    /** GET /home/popular?page=: lanjutan grid Fotografer populer saat Beranda digulir. */
    public function populer(Request $request): JsonResponse
    {
        $pengguna = $this->pengguna($request);
        $favorit = $pengguna ? $pengguna->favorites()->pluck('photographers.id')->all() : [];
        $hasil = $this->populerHalaman(max(1, (int) $request->query('page', 1)), $favorit);

        return response()->json(['data' => $hasil['data'], 'meta' => ['next_page' => $hasil['next_page']]]);
    }

    /** @return array{data: array<int, array>, next_page: int|null} */
    private function populerHalaman(int $halaman, array $favorit): array
    {
        $isi = $this->cari->dasar()->with(['activePackages.category', 'albums.photos'])
            ->orderByDesc('rating_avg')->orderByDesc('rating_count')->orderBy('id')
            ->forPage($halaman, 6)->limit(7)->get();

        return [
            'data' => $isi->take(6)->map(fn ($p) => $this->tanpaSkor($this->cari->kartu($p, null, [], [], $favorit)))->values()->all(),
            'next_page' => $isi->count() > 6 ? $halaman + 1 : null,
        ];
    }

    /** Fotografer yang masih punya jam kosong Sabtu atau Minggu terdekat, paling banyak jam kosongnya di atas. */
    private function kosongAkhirPekan(array $favorit): array
    {
        // Sabtu dan Minggu terdekat mulai besok; kalau hari ini Sabtu, cukup Minggu besok.
        $hari = [];
        for ($t = today()->addDay(); ! $t->isMonday(); $t = $t->copy()->addDay()) {
            if ($t->isWeekend()) {
                $hari[] = $t;
            }
        }

        return $this->cari->dasar()->with(['activePackages.category', 'albums.photos'])
            ->orderByDesc('rating_avg')->limit(30)->get()
            ->map(function ($p) use ($hari, $favorit) {
                // Kosong berarti paket terpendek masih muat; jam kosong dihitung per jam mulai.
                $terpendek = max(1, (int) $p->activePackages->min('duration_hours'));
                $terbaik = collect($hari)->map(fn ($t) => [$t, $this->jadwal->jamMulai($p, $t, $terpendek) === [] ? 0 : count($this->jadwal->jamMulai($p, $t, 1))])
                    ->sortByDesc(1)->first();
                if (! $terbaik || $terbaik[1] === 0) {
                    return null;
                }

                return $this->tanpaSkor($this->cari->kartu($p, null, [], [], $favorit))
                    + ['free_date' => $terbaik[0]->toDateString(), 'free_hours' => $terbaik[1]];
            })
            ->filter()->sortByDesc('free_hours')->take(6)->values()->all();
    }

    /** GET /search/suggest?q= */
    public function saran(Request $request): JsonResponse
    {
        $kata = (string) $request->query('q', '');
        if (mb_strlen(trim($kata)) < 2) {
            return response()->json(['data' => [], 'did_you_mean' => null, 'popular' => $this->cari->populer()]);
        }

        return response()->json($this->cari->saran($kata));
    }

    /** GET /photographers: hasil pencarian. */
    public function index(Request $request): JsonResponse
    {
        $f = $this->validasiCari($request, tanggalWajib: false);
        $pengguna = $this->pengguna($request);
        $hasil = $this->cari->cari($f, $pengguna);

        // Pencarian terakhir: simpan dari halaman pertama saja, yang sama digantikan supaya tidak dobel.
        if ($pengguna && (int) ($f['page'] ?? 1) === 1) {
            $label = trim((string) ($hasil['meta']['corrected_to'] ?? $f['q'] ?? '')) ?: strstr($hasil['meta']['title'], ' di ', true);
            $kategori = $f['category_id'] ?? (! empty($f['photo_type_id']) ? PhotoType::whereKey($f['photo_type_id'])->value('category_id') : null);
            $isi = ['query' => $label, 'category_id' => $kategori, 'city_id' => $f['city_id'], 'event_date' => $f['date'] ?? null];
            $pengguna->searchHistory()->where(['query' => $label, 'city_id' => $f['city_id']])->delete();
            $pengguna->searchHistory()->create($isi);
        }

        return response()->json($hasil);
    }

    /** GET /photographers/{slug}/alternatives?date=&start_time=: fotografer lain yang kosong (ALUR 3.4). */
    public function alternatif(Request $request, string $slug): JsonResponse
    {
        $p = $this->temukan($slug);
        $f = $this->validasiCari($request);
        $hasil = $this->cari->cari(['sort' => 'rating'] + $f + ['except_id' => $p->id], $this->pengguna($request));

        return response()->json(['data' => $hasil['data'], 'meta' => $hasil['meta']]);
    }

    /** GET /compare?ids=1,2,3&date=&photo_type_id=: bandingkan 2 sampai 3 fotografer (C165). */
    public function bandingkan(Request $request): JsonResponse
    {
        $d = $request->validate([
            'ids' => ['required', 'string', 'regex:/^\d+(,\d+){1,2}$/'],
            'date' => ['nullable', 'date_format:Y-m-d'],
            'photo_type_id' => ['nullable', 'integer'],
            'lat' => ['nullable', 'numeric', 'required_with:lng'],
            'lng' => ['nullable', 'numeric', 'required_with:lat'],
        ], ['ids.regex' => 'Pilih 2 sampai 3 fotografer.']);
        $ids = array_values(array_unique(array_map('intval', explode(',', $d['ids']))));
        $tanggal = ! empty($d['date']) ? Carbon::parse($d['date']) : null;
        $f = $request->only(['lat', 'lng']) + ['_kategori' => ! empty($d['photo_type_id']) ? PhotoType::whereKey($d['photo_type_id'])->pluck('category_id')->all() : []];
        $muat = ['activePackages.category', 'albums.photos', 'equipment' => fn ($q) => $q->where('status', 'disetujui')];
        $daftar = $this->cari->dasar()->whereIn('id', $ids)->with($tanggal ? [...$muat, ...LayananJadwal::muatUntukTanggal($tanggal)] : $muat)->get()
            ->sortBy(fn ($p) => array_search($p->id, $ids, true))
            ->map(fn ($p) => $this->tanpaSkor($this->cari->kartu($p, $tanggal, $f)) + [
                'camera' => $p->equipment->firstWhere('type', 'kamera')?->brand_model,
                'sessions_done' => (int) $p->sessions_done,
                'experience_years' => (int) $p->experience_years,
            ])->values();

        return response()->json(['data' => $daftar]);
    }

    /** GET /photographers/{slug}: profil lengkap (ALUR 3.5). */
    public function tampil(Request $request, string $slug): JsonResponse
    {
        $p = $this->temukan($slug);
        $p->load(['activePackages.category', 'albums.photos', 'albums.category', 'equipment' => fn ($q) => $q->where('status', 'disetujui')]);
        $pengguna = $this->pengguna($request);
        $publik = Storage::disk('public');

        if ($pengguna && $pengguna->id !== $p->user_id) {
            $pengguna->recentViews()->where('photographer_id', $p->id)->delete();
            $pengguna->recentViews()->create(['photographer_id' => $p->id, 'viewed_at' => now()]);
        }

        // Paket per kategori, kategori diurutkan seperti katalog (ALUR 3.5 tab Paket).
        $paket = $p->activePackages->sortBy(fn ($k) => [$k->category->sort ?? 99, $k->sort, $k->price])
            ->groupBy('category_id')
            ->map(fn ($grup) => [
                'category_id' => $grup->first()->category_id,
                'category' => $grup->first()->category->name,
                'price_from' => (int) $grup->min('price'),
                'packages' => $grup->map(fn ($k) => $k->data())->values(),
            ])->values();

        $album = $p->albums->sortBy('sort')->map(fn ($a) => [
            'id' => $a->id,
            'title' => $a->title,
            'category' => $a->category?->name,
            'location' => $a->location,
            'taken_month' => $a->taken_month?->toDateString(),
            'photo_count' => $a->photos->count(),
            'cover_url' => ($c = $a->photos->firstWhere('id', $a->cover_photo_id) ?? $a->photos->first()) ? $publik->url($c->path) : null,
            'photos' => $a->photos->map(fn ($f) => ['id' => $f->id, 'url' => $publik->url($f->path)])->values(),
        ])->values();

        $kartu = $this->cari->kartu($p, null, $request->only(['lat', 'lng']), [], $pengguna ? $pengguna->favorites()->pluck('photographers.id')->all() : []);

        return response()->json(['data' => [
            ...$this->tanpaSkor($kartu),
            'bio' => $p->bio,
            'experience_years' => (int) $p->experience_years,
            'style' => $p->style,
            'sessions_done' => (int) $p->sessions_done,
            'reply_time' => null, // dihitung dari chat setelah fitur chat ada
            'booking_mode' => $p->booking_mode,
            'share_url' => rtrim(config('ciis.alamat_publik'), '/').'/'.$p->slug,
            'header_photos' => $album->flatMap(fn ($a) => collect($a['photos'])->pluck('url'))->values(),
            'packages' => $paket,
            'albums' => $album,
            'equipment' => $p->equipment->map(fn ($e) => ['type' => $e->type, 'name' => $e->brand_model])->values(),
            'reviews_summary' => $this->ringkasanUlasan($p),
        ]]);
    }

    /** GET /photographers/{slug}/availability?month=2026-12: status tiap tanggal untuk kalender (C037). */
    public function ketersediaan(Request $request, string $slug): JsonResponse
    {
        $p = $this->temukan($slug);
        $data = $request->validate(['month' => ['nullable', 'date_format:Y-m']]);
        $awal = Carbon::createFromFormat('Y-m-d', ($data['month'] ?? today()->addDay()->format('Y-m')).'-01')->startOfDay();
        $p->load(['availabilityRules', 'blockedDates' => fn ($q) => $q->whereBetween('date', [$awal->toDateString(), $awal->copy()->endOfMonth()->toDateString()]),
            'orders' => fn ($q) => $q->whereBetween('event_date', [$awal->toDateString(), $awal->copy()->endOfMonth()->toDateString()])->memakaiJadwal()]);

        $hari = [];
        for ($t = $awal->copy(); $t->month === $awal->month; $t->addDay()) {
            $hari[] = ['date' => $t->toDateString(), 'status' => $this->jadwal->statusTanggal($p, $t)];
        }

        return response()->json(['data' => $hari, 'meta' => [
            'month' => $awal->format('Y-m'),
            'min_date' => today()->addDay()->toDateString(),
            'max_date' => today()->addMonthsNoOverflow(6)->toDateString(),
        ]]);
    }

    /** GET /photographers/{slug}/reach?lat=&lng=: apakah titik lokasi acara ada di kota layanan fotografer. */
    public function jangkauan(Request $request, string $slug): JsonResponse
    {
        $p = $this->temukan($slug);
        $d = $request->validate(['lat' => ['required', 'numeric', 'between:-90,90'], 'lng' => ['required', 'numeric', 'between:-180,180']]);

        return response()->json(['data' => [
            'reachable' => $this->cari->terjangkau($p, (float) $d['lat'], (float) $d['lng']),
            'cities' => $p->cities()->pluck('name')->all(),
        ]]);
    }

    /** GET /photographers/{slug}/slots?date=&package_id=: jam mulai yang masih kosong sepanjang durasi paket. */
    public function slot(Request $request, string $slug): JsonResponse
    {
        $p = $this->temukan($slug);
        $data = $request->validate([
            'date' => ['required', 'date_format:Y-m-d'],
            'package_id' => ['nullable', 'integer'],
        ]);
        $tanggal = Carbon::parse($data['date']);
        $paket = ! empty($data['package_id']) ? $p->activePackages()->find($data['package_id']) : $p->activePackages()->reorder('price')->first();
        $durasi = (int) ($paket?->duration_hours ?? 1);
        $kosong = $this->jadwal->bolehDipilih($tanggal) ? $this->jadwal->jamMulai($p, $tanggal, $durasi) : [];

        return response()->json(['data' => $kosong, 'meta' => ['date' => $tanggal->toDateString(), 'duration' => $durasi]]);
    }

    /** GET /photographers/{slug}/reviews */
    public function ulasan(Request $request, string $slug): JsonResponse
    {
        // Filter per bintang di tab Ulasan (C036).
        $v = $request->validate(['rating' => ['nullable', 'integer', 'between:1,5'], 'with_photos' => ['nullable', 'boolean']]);
        $bintang = $v['rating'] ?? null;
        $p = $this->temukan($slug);
        $publik = Storage::disk('public');
        $hal = Review::where('photographer_id', $p->id)->where('is_hidden', false)->with('customer:id,name', 'order:id,package_name', 'photos')
            ->when($bintang, fn ($q) => $q->where('rating', $bintang))
            ->when($v['with_photos'] ?? false, fn ($q) => $q->has('photos'))
            ->latest()->paginate(10);

        return response()->json([
            'data' => collect($hal->items())->map(fn (Review $r) => [
                'id' => $r->id,
                'customer_name' => $r->customer?->name ?? 'Pelanggan Ciis',
                'package' => $r->order?->package_name,
                'event_date' => $r->order?->event_date?->toDateString(),
                'rating' => (int) $r->rating,
                'body' => $r->body,
                'compliments' => $r->compliments ?? [],
                'photos' => $r->photos->map(fn ($f) => $publik->url($f->path))->values(),
                'reply' => $r->reply,
                'created_at' => $r->created_at->toIso8601String(),
            ]),
            'summary' => $this->ringkasanUlasan($p),
            'meta' => ['page' => $hal->currentPage(), 'last_page' => $hal->lastPage(), 'total' => $hal->total()],
        ]);
    }

    private function ringkasanUlasan(Photographer $p): array
    {
        $jumlah = Review::where('photographer_id', $p->id)->where('is_hidden', false)
            ->selectRaw('rating, count(*) as n')->groupBy('rating')->pluck('n', 'rating');

        return [
            'avg' => round((float) $p->rating_avg, 1),
            'count' => (int) $p->rating_count,
            'distribution' => collect([5, 4, 3, 2, 1])->mapWithKeys(fn ($b) => [$b => (int) ($jumlah[$b] ?? 0)]),
            'with_photos' => Review::where('photographer_id', $p->id)->where('is_hidden', false)->has('photos')->count(),
        ];
    }

    /** Tanpa tanggal (Kapan saja) hanya untuk daftar hasil; alternatif fotografer tetap butuh tanggal. */
    private function validasiCari(Request $request, bool $tanggalWajib = true): array
    {
        return $request->validate([
            'city_id' => ['required', 'integer', 'exists:cities,id'],
            'date' => [$tanggalWajib ? 'required' : 'nullable', 'date_format:Y-m-d'],
            'photo_type_id' => ['nullable', 'integer', 'exists:photo_types,id'],
            'category_id' => ['nullable', 'integer', 'exists:categories,id'],
            'q' => ['nullable', 'string', 'max:100'],
            'exact' => ['nullable', 'boolean'],
            'start_time' => ['nullable', 'date_format:H:i'],
            'min_price' => ['nullable', 'integer', 'min:0'],
            'max_price' => ['nullable', 'integer', 'min:0'],
            'min_rating' => ['nullable', 'numeric', 'between:0,5'],
            'instant_only' => ['nullable', 'boolean'],
            'sort' => ['nullable', 'in:'.implode(',', LayananCari::URUTAN)],
            'lat' => ['nullable', 'numeric', 'between:-90,90', 'required_with:lng'],
            'lng' => ['nullable', 'numeric', 'between:-180,180', 'required_with:lat'],
            'page' => ['nullable', 'integer', 'min:1'],
        ], [
            'city_id.required' => 'Pilih kota dulu.',
            'date.required' => 'Pilih tanggal acara dulu.',
        ]);
    }

    private function temukan(string $slug): Photographer
    {
        return $this->cari->dasar()->where('slug', $slug)->firstOrFail();
    }

    private function pengguna(Request $request): ?User
    {
        $u = $request->user('sanctum');

        return $u instanceof User ? $u : null;
    }

    private function tanpaSkor(array $kartu): array
    {
        unset($kartu['_skor']);

        return $kartu;
    }
}
