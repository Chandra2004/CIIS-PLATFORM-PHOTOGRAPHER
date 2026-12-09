<?php

namespace App\Services;

use App\Enums\StatusPengajuan;
use App\Exceptions\GalatApi;
use App\Models\Category;
use App\Models\City;
use App\Models\District;
use App\Models\Photographer;
use App\Models\PhotoType;
use App\Models\SearchHistory;
use App\Models\User;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/**
 * Pencarian fotografer (ALUR 3.2 sampai 3.4, RULES 2). Yang tampil hanya fotografer terverifikasi, Online,
 * punya rekening terverifikasi dan paket aktif di kategori yang dicari, melayani kota itu,
 * dan masih punya jam kosong sepanjang durasi paket termurahnya di tanggal itu.
 */
class LayananCari
{
    public const PER_HALAMAN = 20;

    public const URUTAN = ['cocok', 'terdekat', 'rating', 'termurah', 'termahal'];

    public function __construct(private LayananJadwal $jadwal) {}

    /** Fotografer yang boleh tampil ke pelanggan. */
    public function dasar(): Builder
    {
        return Photographer::query()
            ->where('application_status', StatusPengajuan::Disetujui)
            ->where('is_online', true)
            ->whereHas('activePackages')
            ->whereHas('bankAccount', fn (Builder $b) => $b->whereNotNull('verified_at'))
            ->where(fn (Builder $q) => $q->whereNull('frozen_until')->orWhere('frozen_until', '<', now()));
    }

    /**
     * @param  array{city_id:int, date:string, photo_type_id?:int, category_id?:int, q?:string, exact?:bool, start_time?:string,
     *     duration?:int, min_price?:int, max_price?:int, min_rating?:float, instant_only?:bool, sort?:string, lat?:float, lng?:float,
     *     page?:int, except_id?:int}  $f
     */
    public function cari(array $f, ?User $pengguna = null): array
    {
        $kota = City::findOrFail($f['city_id']);
        if ($kota->status !== 'aktif') {
            throw new GalatApi('kota_segera_hadir', "Ciis belum tersedia di {$kota->name}. Segera hadir.", 422);
        }
        // Tanpa tanggal (Kapan saja): tampilkan fotografer yang masih punya tanggal kosong dalam 30 hari ke depan.
        $tanggal = empty($f['date']) ? null : Carbon::parse($f['date'])->startOfDay();
        if ($tanggal && ! $this->jadwal->bolehDipilih($tanggal)) {
            throw new GalatApi('tanggal_tidak_bisa', 'Pilih tanggal mulai besok sampai 6 bulan ke depan.', 422, ['fields' => ['date' => ['Pilih tanggal mulai besok sampai 6 bulan ke depan.']]]);
        }

        // Kata kunci yang salah ketik dibetulkan ke nama jenis foto atau kategori terdekat (ALUR 3.2, layar C190).
        $kata = trim((string) ($f['q'] ?? ''));
        $dikoreksiDari = null;
        if ($kata !== '' && empty($f['exact']) && ($betul = $this->koreksi($kata)) !== null) {
            $dikoreksiDari = $kata;
            $kata = $betul;
        }
        $jenisIds = $this->jenisDicari($f, $kata);
        $f['_kategori'] = $jenisIds ? PhotoType::whereIn('id', $jenisIds)->distinct()->pluck('category_id')->all() : [];

        $q = $this->dasar()
            ->whereHas('cities', fn ($c) => $c->whereKey($kota->id))
            ->whereHas('activePackages', fn ($k) => $f['_kategori'] ? $k->whereIn('category_id', $f['_kategori']) : $k)
            ->with(['activePackages.category', 'albums.photos', ...($tanggal ? LayananJadwal::muatUntukTanggal($tanggal) : LayananJadwal::muatUntukRentang(...$this->rentangFleksibel()))]);
        // Kata kunci yang bukan jenis foto dan bukan nama kota dianggap nama fotografer.
        if ($kata !== '' && ! $jenisIds && ! City::where('name', 'like', $kata)->exists()) {
            $q->where('display_name', 'like', '%'.$kata.'%');
        }
        if (! empty($f['except_id'])) {
            $q->whereKeyNot($f['except_id']);
        }

        $favorit = $pengguna ? $pengguna->favorites()->pluck('photographers.id')->all() : [];
        $semua = $q->get()
            ->map(fn (Photographer $p) => $this->kartu($p, $tanggal, $f, $jenisIds, $favorit) + ($tanggal ? [] : ['free_dates' => $this->tanggalKosong($p)]))
            ->filter(fn ($k) => $tanggal ? $k['free_times'] !== [] : $k['free_dates'] !== [])
            ->filter(fn ($k) => ! $tanggal || empty($f['start_time']) || in_array(substr($f['start_time'], 0, 5), $k['free_times'], true))
            ->values();

        // Rentang harga dari semua hasil, untuk slider di lembar Filter (C029).
        $rentang = ['min' => $semua->min('price'), 'max' => $semua->max('price')];

        $hasil = $semua
            ->filter(fn ($k) => empty($f['min_price']) || $k['price'] >= $f['min_price'])
            ->filter(fn ($k) => empty($f['max_price']) || $k['price'] <= $f['max_price'])
            ->filter(fn ($k) => empty($f['min_rating']) || $k['rating_avg'] >= (float) $f['min_rating'])
            ->filter(fn ($k) => empty($f['instant_only']) || $k['is_instant'])
            ->values();
        $hasil = $this->urutkan($hasil, $f['sort'] ?? 'cocok');

        // Disorot: slot terpisah untuk Pro, maksimal 2, tampil di atas halaman pertama. Fotografer yang sudah Disorot
        // tidak diulang di daftar utama, dan urutan daftar utama tetap tanpa mendahulukan Pro.
        $halaman = max(1, (int) ($f['page'] ?? 1));
        $semuaDisorot = $hasil->where('is_pro', true)->sortByDesc('rating_avg')->take(2)->values();
        $idDisorot = $semuaDisorot->pluck('id')->all();
        $isi = $hasil->reject(fn ($k) => in_array($k['id'], $idDisorot, true))->values()->forPage($halaman, self::PER_HALAMAN)->values();
        $disorot = $halaman === 1 ? $semuaDisorot : collect();

        return [
            'data' => $isi->map(fn ($k) => collect($k)->except('_skor')->all())->all(),
            'featured' => $disorot->map(fn ($k) => collect($k)->except('_skor')->all())->all(),
            'meta' => [
                'total' => $hasil->count(), 'page' => $halaman, 'last_page' => max(1, (int) ceil($hasil->count() / self::PER_HALAMAN)),
                'price_range' => $rentang, 'title' => $this->judul($f, $kata, $kota), 'date' => $tanggal?->toDateString(),
                'corrected_from' => $dikoreksiDari, 'corrected_to' => $dikoreksiDari ? $kata : null,
            ],
        ];
    }

    /** @return array{0: Carbon, 1: Carbon} Besok sampai 30 hari ke depan, untuk pencarian tanpa tanggal. */
    private function rentangFleksibel(): array
    {
        return [today()->addDay(), today()->addDays(30)];
    }

    /** Tanggal dalam 30 hari ke depan yang masih muat untuk paket terpendek fotografer (kartu "Kosong bulan ini"). */
    private function tanggalKosong(Photographer $p): array
    {
        [$awal, $akhir] = $this->rentangFleksibel();
        $terpendek = max(1, (int) $p->activePackages->min('duration_hours'));
        $hasil = [];
        for ($t = $awal->copy(); $t->lte($akhir); $t = $t->copy()->addDay()) {
            if ($this->jadwal->jamMulai($p, $t, $terpendek) !== []) {
                $hasil[] = $t->toDateString();
            }
        }

        return $hasil;
    }

    /** Isi kartu fotografer di hasil pencarian, beranda, dan favorit. Tanpa $tanggal: tanpa jam kosong. */
    public function kartu(Photographer $p, ?Carbon $tanggal = null, array $f = [], array $jenisIds = [], array $favorit = []): array
    {
        // Harga di kartu: paket termurah di kategori yang dicari; tanpa kategori, termurah dari semua (RULES 2).
        $paket = ! empty($f['_kategori']) ? $p->activePackages->whereIn('category_id', $f['_kategori']) : $p->activePackages;
        $termurah = $paket->sortBy('price')->first();
        $jarak = $this->jarak($p, $f['lat'] ?? null, $f['lng'] ?? null);
        $jamKosong = $tanggal && $termurah ? $this->jadwal->jamMulai($p, $tanggal, (int) $termurah->duration_hours) : [];

        $kartu = [
            'id' => $p->id,
            'slug' => $p->slug,
            'name' => $p->display_name,
            'short_name' => $this->namaPendek($p->display_name),
            'cover_url' => $this->sampul($p),
            'rating_avg' => round((float) $p->rating_avg, 1),
            'rating_count' => (int) $p->rating_count,
            'is_verified' => true,
            'is_experienced' => (bool) $p->is_experienced,
            'is_instant' => $p->booking_mode === 'instan',
            'is_pro' => $p->isPro(),
            'is_favorite' => in_array($p->id, $favorit, true),
            'distance_km' => $jarak,
            // Titik di peta Hasil: area dasar dibulatkan sekitar 1 km, bukan alamat persis fotografer.
            'lat' => $p->base_lat === null ? null : round((float) $p->base_lat, 2),
            'lng' => $p->base_lng === null ? null : round((float) $p->base_lng, 2),
            'price' => (int) ($termurah?->price ?? 0),
            'price_is_from' => $paket->count() > 1,
            'category' => $termurah?->category?->name,
            'free_times' => $jamKosong,
        ];
        $kartu['_skor'] = $this->skorCocok($kartu, $p);

        return $kartu;
    }

    /** Saran saat mengetik dan "Mungkin maksudmu" (API.md bagian 3). */
    public function saran(string $kata): array
    {
        $kata = trim($kata);
        $suka = '%'.$kata.'%';
        $jenis = PhotoType::where('name', 'like', $suka)->with('category:id,name')->limit(5)->get()
            ->map(fn ($j) => ['type' => 'jenis_foto', 'id' => $j->id, 'label' => $j->name, 'subtitle' => $j->category?->name]);
        $kategori = Category::where('is_active', true)->where('name', 'like', $suka)->limit(3)->get()
            ->map(fn ($k) => ['type' => 'kategori', 'id' => $k->id, 'label' => $k->name, 'subtitle' => 'Kategori']);
        $kota = City::where('name', 'like', $suka)->limit(3)->get()
            ->map(fn ($c) => ['type' => 'kota', 'id' => $c->id, 'label' => $c->name, 'subtitle' => $c->status === 'aktif' ? 'Kota' : 'Segera hadir']);
        $orang = $this->dasar()->where('display_name', 'like', $suka)->limit(5)->get()
            ->map(fn ($p) => ['type' => 'fotografer', 'id' => $p->id, 'slug' => $p->slug, 'label' => $p->display_name, 'subtitle' => 'Fotografer']);

        $hasil = $kategori->concat($jenis)->concat($kota)->concat($orang)->take(8)->values();

        return ['data' => $hasil->all(), 'did_you_mean' => $hasil->isEmpty() ? $this->koreksi($kata) : null];
    }

    /** Pencarian populer 7 hari terakhir, cadangan daftar tetap kalau belum ada riwayat. */
    public function populer(): array
    {
        $dariRiwayat = SearchHistory::where('created_at', '>=', now()->subDays(7))->whereNotNull('query')
            ->selectRaw('query, count(*) as jumlah')->groupBy('query')->orderByDesc('jumlah')->limit(6)->pluck('query')->all();

        return array_values(array_unique([...$dariRiwayat, 'Wisuda', 'Prewedding', 'Ulang tahun', 'Produk toko online', 'Keluarga']));
    }

    /** Nama jenis foto atau kategori terdekat untuk kata yang salah ketik, misalnya "Wisdua" menjadi "Wisuda". */
    public function koreksi(string $kata): ?string
    {
        $k = Str::lower(trim($kata));
        if (mb_strlen($k) < 4) {
            return null;
        }
        $nama = PhotoType::pluck('name')->concat(Category::pluck('name'))->concat(City::pluck('name'));
        if ($nama->contains(fn ($n) => Str::contains(Str::lower($n), $k)) || $this->dasar()->where('display_name', 'like', "%{$kata}%")->exists()) {
            return null; // sudah cocok, tidak perlu dibetulkan
        }
        $terbaik = null;
        $jarakTerbaik = PHP_INT_MAX;
        foreach ($nama as $n) {
            foreach ([Str::lower($n), ...explode(' ', Str::lower($n))] as $calon) {
                $d = levenshtein($k, $calon);
                if ($d < $jarakTerbaik && $d <= max(1, intdiv(mb_strlen($calon), 3))) {
                    [$terbaik, $jarakTerbaik] = [$n, $d];
                }
            }
        }

        return $terbaik;
    }

    /** Jarak dari kecamatan area dasar ke lokasi acara atau HP pelanggan, dibulatkan (RULES 2). */
    /**
     * Kota layanan fotografer yang menjangkau titik ini, atau null kalau tidak ada.
     * shortcut: kota sebuah titik = kota kecamatan terdekat dalam 10 km (belum ada batas wilayah kota); ganti dengan poligon kota saat kota layanan bertambah.
     */
    public function terjangkau(Photographer $p, float $lat, float $lng): bool
    {
        $terdekat = District::all()->map(fn (District $k) => [$k->city_id, $this->km((float) $k->lat, (float) $k->lng, $lat, $lng)])
            ->sortBy(1)->first();

        return $terdekat !== null && $terdekat[1] <= 10 && $p->cities()->whereKey($terdekat[0])->exists();
    }

    private function km(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) ** 2 + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;

        return 6371 * 2 * atan2(sqrt($a), sqrt(1 - $a));
    }

    public function jarak(Photographer $p, $lat, $lng): ?int
    {
        if ($lat === null || $lng === null || $p->base_lat === null) {
            return null;
        }

        return max(1, (int) round($this->km((float) $p->base_lat, (float) $p->base_lng, (float) $lat, (float) $lng)));
    }

    public function sampul(Photographer $p): ?string
    {
        $album = $p->albums->sortBy('sort')->first();
        $foto = $album ? ($album->photos->firstWhere('id', $album->cover_photo_id) ?? $album->photos->first()) : null;

        return $foto ? Storage::disk('public')->url($foto->thumb_path ?? $foto->path) : null;
    }

    /** "Brian Yudha Alfid Prawira" menjadi "Brian Yudha A. P." untuk kartu yang sempit. */
    public function namaPendek(string $nama): string
    {
        $kata = preg_split('/\s+/', trim($nama));
        if (count($kata) <= 3) {
            return $nama;
        }

        return implode(' ', array_slice($kata, 0, 2)).' '.implode(' ', array_map(fn ($k) => mb_substr($k, 0, 1).'.', array_slice($kata, 2)));
    }

    /** Id jenis foto yang dicari: dari jenis foto, kategori, atau kata kunci yang sama dengan nama jenis/kategori. */
    private function jenisDicari(array $f, string $kata): array
    {
        if (! empty($f['photo_type_id'])) {
            return [(int) $f['photo_type_id']];
        }
        if (! empty($f['category_id'])) {
            return PhotoType::where('category_id', $f['category_id'])->pluck('id')->all();
        }
        if ($kata === '') {
            return [];
        }
        $jenis = PhotoType::where('name', 'like', '%'.$kata.'%')->pluck('id');
        $dariKategori = PhotoType::whereIn('category_id', Category::where('name', 'like', '%'.$kata.'%')->pluck('id'))->pluck('id');

        return $jenis->concat($dariKategori)->unique()->values()->all();
    }

    private function urutkan(Collection $hasil, string $urutan): Collection
    {
        $urut = match ($urutan) {
            'terdekat' => $hasil->sortBy(fn ($k) => $k['distance_km'] ?? PHP_INT_MAX),
            'rating' => $hasil->sortBy([['rating_avg', 'desc'], ['rating_count', 'desc']]),
            'termurah' => $hasil->sortBy('price'),
            'termahal' => $hasil->sortByDesc('price'),
            default => $hasil->sortByDesc('_skor'),
        };

        return $urut->values();
    }

    /** Paling cocok: gabungan rating, pengalaman sesi, dan jarak. Pro tidak mendapat nilai tambah (RULES 2). */
    private function skorCocok(array $k, Photographer $p): float
    {
        $rating = $k['rating_count'] > 0 ? $k['rating_avg'] / 5 : 0.6;
        $sesi = min((int) $p->sessions_done, 200) / 200;
        $dekat = $k['distance_km'] === null ? 0.5 : 1 - min($k['distance_km'], 30) / 30;

        return round($rating * 0.5 + $sesi * 0.2 + $dekat * 0.2 + ($k['is_experienced'] ? 0.1 : 0), 4);
    }

    private function judul(array $f, string $kata, City $kota): string
    {
        $apa = ! empty($f['photo_type_id']) ? PhotoType::find($f['photo_type_id'])?->name
            : (! empty($f['category_id']) ? Category::find($f['category_id'])?->name : ($kata !== '' ? Str::ucfirst($kata) : 'Fotografer'));

        return "{$apa} di {$kota->name}";
    }
}
