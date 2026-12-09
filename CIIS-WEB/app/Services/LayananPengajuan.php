<?php

namespace App\Services;

use App\Enums\StatusPengajuan;
use App\Exceptions\GalatApi;
use App\Models\Album;
use App\Models\BankAccount;
use App\Models\District;
use App\Models\Equipment;
use App\Models\Photographer;
use App\Models\PhotoType;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/**
 * Pengajuan jadi fotografer, 3 langkah tersimpan otomatis sebagai draf (ALUR 4.1):
 * data diri dan layanan, foto KTP dan cek wajah, lalu 6 foto terbaik. Paket, rekening, dan data lain
 * diisi setelah disetujui (ALUR 4.1a). File KTP dan selfie disimpan di disk privat; foto portofolio di disk publik.
 */
class LayananPengajuan
{
    public const BAGIAN = ['basics', 'identity', 'portfolio'];

    public const JUMLAH_FOTO = 6;

    public const ALBUM_PERTAMA = 'Karya terbaik';

    public const MIN_MEGAPIXEL = 20;

    /** Draf milik akun ini; dibuat otomatis saat pertama kali dibuka. */
    public function drafUntuk(User $user): Photographer
    {
        return Photographer::firstOrCreate(['user_id' => $user->id], [
            'display_name' => $user->name ?? 'Fotografer Ciis',
            'slug' => $this->slugUnik($user->name ?? 'fotografer'),
            'application_status' => StatusPengajuan::Draf,
        ]);
    }

    /** Draf hanya bisa diubah saat masih draf atau diminta perbaikan. */
    public function pastikanBisaDiubah(Photographer $p): void
    {
        if (! in_array($p->application_status, [StatusPengajuan::Draf, StatusPengajuan::PerluPerbaikan], true)) {
            throw new GalatApi('pengajuan_terkunci', 'Pengajuan sedang diperiksa atau sudah disetujui, jadi tidak bisa diubah dari sini.', 409);
        }
    }

    /** Data setelah disetujui (paket, rekening, peralatan, album) hanya untuk Mitra yang sudah disetujui. */
    public function pastikanDisetujui(Photographer $p): void
    {
        if (! in_array($p->application_status, [StatusPengajuan::Disetujui, StatusPengajuan::DaftarTunggu], true)) {
            throw new GalatApi('bukan_mitra_aktif', 'Bagian ini bisa diisi setelah pengajuan disetujui.', 403);
        }
    }

    /**
     * Langkah 1: nama sesuai KTP, kota domisili, kecamatan area dasar, kategori yang dilayani, Instagram.
     * Kategori disimpan sebagai semua jenis foto di kategori itu; kota domisili menjadi kota pertama yang dilayani.
     *
     * @param  array{ktp_name: string, home_city_id: int, district_id: int, category_ids: list<int>, instagram?: string|null}  $data
     */
    public function simpanDataDiri(Photographer $p, array $data): void
    {
        $this->pastikanBisaDiubah($p);
        $kecamatan = District::findOrFail($data['district_id']);
        if ((int) $kecamatan->city_id !== (int) $data['home_city_id']) {
            throw new GalatApi('isian_salah', 'Kecamatan harus ada di kota domisili.', 422, ['fields' => ['district_id' => ['Pilih kecamatan di kota domisili.']]]);
        }
        DB::transaction(function () use ($p, $data, $kecamatan): void {
            $p->identity()->updateOrCreate([], ['ktp_name' => $data['ktp_name']]);
            $jenis = PhotoType::whereIn('category_id', $data['category_ids'])->pluck('id');
            $p->services()->whereNotIn('photo_type_id', $jenis)->delete();
            foreach ($jenis as $id) {
                $p->services()->firstOrCreate(['photo_type_id' => $id]);
            }
            $p->cities()->syncWithoutDetaching([$data['home_city_id']]);
            $p->update([
                'home_city_id' => $data['home_city_id'], 'instagram' => $data['instagram'] ?? null,
                'district_id' => $kecamatan->id, 'base_lat' => $kecamatan->lat, 'base_lng' => $kecamatan->lng,
            ]);
        });
    }

    /** Langkah 2: NIK, foto KTP, dan selfie yang lolos cek wajah di HP (ML Kit). */
    public function simpanIdentitas(Photographer $p, ?string $nik, ?UploadedFile $fotoKtp, ?UploadedFile $selfie, bool $lolosCekWajah): void
    {
        $this->pastikanBisaDiubah($p);
        $identitas = $p->identity()->firstOrNew();
        // NIK cukup diisi sekali; balasan API hanya memuat versi tersamar.
        if (! empty($nik)) {
            $identitas->nik = $nik;
        } elseif (! $identitas->nik) {
            throw new GalatApi('nik_wajib', 'NIK wajib diisi, 16 angka.', 422, ['fields' => ['nik' => ['NIK wajib diisi, 16 angka.']]]);
        }
        if ($fotoKtp) {
            $identitas->ktp_photo_path = $fotoKtp->store("pengajuan/{$p->id}", 'local');
        }
        if ($selfie) {
            if (! $lolosCekWajah) {
                throw new GalatApi('cek_wajah_belum_lolos', 'Selesaikan cek wajah dulu: kedipkan mata, lalu tolehkan ke kanan.', 422);
            }
            $identitas->selfie_path = $selfie->store("pengajuan/{$p->id}", 'local');
            $identitas->liveness_passed_at = now();
        }
        if (! $identitas->ktp_photo_path || ! $identitas->selfie_path) {
            throw new GalatApi('foto_belum_lengkap', 'Foto KTP dan cek wajah wajib diisi.', 422);
        }
        $identitas->save();
    }

    /**
     * Langkah 3: tepat 6 foto JPG menjadi album pertama "Karya terbaik". Kirim ulang mengganti isi album.
     *
     * @param  list<UploadedFile>  $foto
     */
    public function simpanPortofolio(Photographer $p, array $foto): Album
    {
        $this->pastikanBisaDiubah($p);
        $kategori = $p->services()->with('photoType')->get()->pluck('photoType.category_id')->filter()->first()
            ?? throw new GalatApi('data_diri_belum_ada', 'Isi data diri dan kategori yang dilayani dulu.', 422);

        return DB::transaction(function () use ($p, $foto, $kategori): Album {
            $album = $p->albums()->firstOrCreate(['title' => self::ALBUM_PERTAMA], ['category_id' => $kategori, 'sort' => 0]);
            Storage::disk('public')->delete($album->photos()->pluck('path')->all());
            $album->update(['cover_photo_id' => null]);
            $album->photos()->delete();
            foreach ($foto as $i => $f) {
                $album->photos()->create(['path' => $f->store("portofolio/{$p->id}/{$album->id}", 'public'), 'sort' => $i]);
            }
            $album->update(['cover_photo_id' => $album->photos()->value('id')]);

            return $album->load('photos');
        });
    }

    /** @param array{type: string, brand_model: string, megapixel?: int|null} $data */
    public function tambahAlat(Photographer $p, array $data, UploadedFile $foto, ?UploadedFile $fotoSeri): Equipment
    {
        $this->pastikanDisetujui($p);
        if ($data['type'] === 'kamera' && ($data['megapixel'] ?? 0) < self::MIN_MEGAPIXEL) {
            throw new GalatApi('kamera_kurang', 'Kamera minimal 20 MP, DSLR atau mirrorless. Kamera HP tidak diterima.', 422, ['fields' => ['megapixel' => ['Kamera minimal 20 MP.']]]);
        }

        return $p->equipment()->create($data + [
            'photo_path' => $foto->store("alat/{$p->id}", 'public'),
            'serial_photo_path' => $fotoSeri?->store("alat/{$p->id}", 'public'),
            'status' => 'menunggu',
        ]);
    }

    public function hapusAlat(Photographer $p, int $alatId): void
    {
        $this->pastikanDisetujui($p);
        $alat = $p->equipment()->findOrFail($alatId);
        Storage::disk('public')->delete(array_filter([$alat->photo_path, $alat->serial_photo_path]));
        $alat->delete();
    }

    /** @param array{bio: string, experience_years: int, style?: string|null} $data */
    public function simpanTentang(Photographer $p, array $data): void
    {
        $this->pastikanDisetujui($p);
        $p->update($data);
    }

    /** @param array{title: string, category_id: int, location?: string|null} $data */
    public function buatAlbum(Photographer $p, array $data): Album
    {
        $this->pastikanDisetujui($p);
        if (! $p->isPro() && $p->albums()->count() >= 6) {
            throw new GalatApi('batas_album', 'Mitra Gratis bisa membuat sampai 6 album. Pro tanpa batas.', 422);
        }

        return $p->albums()->create($data + ['sort' => $p->albums()->count()]);
    }

    /** @param list<UploadedFile> $foto */
    public function tambahFotoAlbum(Photographer $p, int $albumId, array $foto): Album
    {
        $this->pastikanDisetujui($p);
        $album = $p->albums()->findOrFail($albumId);
        $urut = $album->photos()->count();
        foreach ($foto as $f) {
            $album->photos()->create(['path' => $f->store("portofolio/{$p->id}/{$album->id}", 'public'), 'sort' => $urut++]);
        }
        if (! $album->cover_photo_id) {
            $album->update(['cover_photo_id' => $album->photos()->value('id')]);
        }

        return $album->load('photos');
    }

    public function hapusFotoAlbum(Photographer $p, int $albumId, int $fotoId): void
    {
        $this->pastikanDisetujui($p);
        $album = $p->albums()->findOrFail($albumId);
        $foto = $album->photos()->findOrFail($fotoId);
        Storage::disk('public')->delete($foto->path);
        $foto->delete();
        if ($album->cover_photo_id === $fotoId) {
            $album->update(['cover_photo_id' => $album->photos()->value('id')]);
        }
    }

    /** Rekening setelah disetujui. Nama pemilik harus sama dengan nama di KTP (RULES 5). */
    public function simpanRekening(Photographer $p, array $data): BankAccount
    {
        $this->pastikanDisetujui($p);
        $namaKtp = $p->identity?->ktp_name ?? '';
        if ($this->namaPolos($namaKtp) !== $this->namaPolos($data['holder_name'])) {
            throw new GalatApi('nama_rekening_tidak_sama', 'Nama pemilik rekening harus sama dengan nama di KTP.', 422, ['fields' => ['holder_name' => ['Nama rekening tidak sama dengan KTP.']]]);
        }

        return DB::transaction(function () use ($p, $data): BankAccount {
            $p->bankAccount()?->delete();

            // shortcut: rekening dianggap terverifikasi saat nama sama dengan KTP; OTP rekening menyusul bersama Tahap 2.
            return BankAccount::create([
                'photographer_id' => $p->id,
                'bank_code' => $data['bank_code'],
                'account_number' => $data['account_number'],
                'account_last4' => substr($data['account_number'], -4),
                'holder_name' => $data['holder_name'],
                'name_matches_ktp' => true,
                'verified_at' => now(),
            ]);
        });
    }

    /**
     * Kelengkapan 3 langkah beserta kalimat yang kurang, dipakai layar dan saat kirim.
     *
     * @return array<string, array{lengkap: bool, kurang: list<string>}>
     */
    public function kelengkapan(Photographer $p): array
    {
        $p->loadMissing(['identity', 'services', 'albums.photos']);
        $hasil = [];
        $cek = function (string $bagian, array $syarat) use (&$hasil): void {
            $kurang = array_keys(array_filter($syarat, fn (bool $ok): bool => ! $ok));
            $hasil[$bagian] = ['lengkap' => $kurang === [], 'kurang' => $kurang];
        };

        $id = $p->identity;
        $cek('basics', [
            'Isi nama sesuai KTP.' => (bool) $id?->ktp_name,
            'Pilih kota domisili.' => (bool) $p->home_city_id,
            'Pilih kecamatan area dasar.' => (bool) $p->district_id,
            'Pilih minimal 1 kategori.' => $p->services->isNotEmpty(),
        ]);
        $cek('identity', [
            'Isi NIK.' => (bool) $id?->nik,
            'Foto KTP belum ada.' => (bool) $id?->ktp_photo_path,
            'Cek wajah belum selesai.' => (bool) $id?->liveness_passed_at,
        ]);
        $album = $p->albums->firstWhere('title', self::ALBUM_PERTAMA);
        $cek('portfolio', [
            'Pilih 6 foto terbaik.' => ($album?->photos->count() ?? 0) === self::JUMLAH_FOTO,
        ]);

        return $hasil;
    }

    /**
     * Kartu Siap terima pesanan setelah disetujui (ALUR 4.1a): paket dan rekening wajib, sisanya saran.
     *
     * @return list<array{key: string, label: string, level: string, done: bool}>
     */
    public function daftarSiap(Photographer $p): array
    {
        $p->loadMissing(['bankAccount', 'albums.photos', 'equipment']);

        return [
            ['key' => 'paket', 'label' => 'Paket', 'level' => 'wajib', 'done' => $p->activePackages()->exists()],
            ['key' => 'rekening', 'label' => 'Rekening', 'level' => 'wajib', 'done' => (bool) $p->bankAccount?->verified_at],
            ['key' => 'tentang', 'label' => 'Tentang saya', 'level' => 'disarankan', 'done' => filled($p->bio)],
            ['key' => 'album', 'label' => 'Album portofolio', 'level' => 'disarankan', 'done' => $p->albums->sum(fn ($a) => $a->photos->count()) >= 10],
            ['key' => 'peralatan', 'label' => 'Peralatan', 'level' => 'opsional', 'done' => $p->equipment->isNotEmpty()],
            ['key' => 'watermark', 'label' => 'Watermark', 'level' => 'opsional', 'done' => filled($p->watermark_text)],
        ];
    }

    /** Data wajib yang belum ada sebelum boleh Online dan tampil di pencarian. */
    public function kurangUntukTampil(Photographer $p): array
    {
        return collect($this->daftarSiap($p))->where('level', 'wajib')->where('done', false)->pluck('label')->values()->all();
    }

    /** Kirim pengajuan: 3 langkah lengkap, pernyataan kamera milik sendiri, dan Syarat Mitra Fotografer disetujui. */
    public function kirim(Photographer $p): void
    {
        $this->pastikanBisaDiubah($p);
        $kurang = collect($this->kelengkapan($p))->filter(fn ($b) => ! $b['lengkap']);
        if ($kurang->isNotEmpty()) {
            throw new GalatApi('pengajuan_belum_lengkap', 'Masih ada yang belum lengkap: '.$kurang->flatMap(fn ($b) => $b['kurang'])->first(), 422, ['sections' => $kurang->map(fn ($b) => $b['kurang'])->all()]);
        }
        $p->update(['application_status' => StatusPengajuan::Menunggu, 'submitted_at' => now(), 'own_camera_confirmed_at' => now(), 'review_notes' => null]);
    }

    private function namaPolos(string $nama): string
    {
        return preg_replace('/[^A-Z]/', '', Str::upper(Str::ascii($nama)));
    }

    private function slugUnik(string $nama): string
    {
        $dasar = Str::limit(str_replace('-', '', Str::slug($nama)), 24, '') ?: 'fotografer';
        $slug = $dasar;
        $i = 2;
        while (Photographer::where('slug', $slug)->exists()) {
            $slug = $dasar.$i++;
        }

        return $slug;
    }
}
