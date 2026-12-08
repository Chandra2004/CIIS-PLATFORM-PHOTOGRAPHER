<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\GalatApi;
use App\Http\Controllers\Controller;
use App\Http\Resources\PengajuanResource;
use App\Models\Photographer;
use App\Services\LayananPengajuan;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/** Pengajuan jadi fotografer 3 langkah dari aplikasi Ciis Mitra, lalu data setelah disetujui (API.md bagian 8, ALUR 4.1). */
class PengajuanController extends Controller
{
    private const FOTO = ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:10240'];

    public function __construct(private LayananPengajuan $pengajuan) {}

    public function tampil(Request $request): PengajuanResource
    {
        return $this->balas($this->pengajuan->drafUntuk($request->user()));
    }

    /** PUT /mitra/application/basics: langkah 1, data diri dan layanan. */
    public function dataDiri(Request $request): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $data = $request->validate([
            'ktp_name' => ['required', 'string', 'min:3', 'max:100'],
            'home_city_id' => ['required', 'exists:cities,id'],
            'district_id' => ['required', 'exists:districts,id'],
            'category_ids' => ['required', 'array', 'min:1'],
            'category_ids.*' => ['integer', 'exists:categories,id'],
            'instagram' => ['nullable', 'string', 'max:60'],
        ], ['category_ids.required' => 'Pilih minimal 1 kategori.', 'district_id.required' => 'Pilih kecamatan area dasar.', 'home_city_id.required' => 'Pilih kota domisili.']);
        $this->pengajuan->simpanDataDiri($p, $data);

        return $this->balas($p);
    }

    /** POST /mitra/application/identity: langkah 2, NIK, foto KTP, dan selfie cek wajah. */
    public function identitas(Request $request): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $request->validate([
            'nik' => ['nullable', 'digits:16'],
            'ktp_photo' => ['sometimes', ...self::FOTO],
            'selfie' => ['sometimes', ...self::FOTO],
            'liveness_passed' => ['sometimes', 'boolean'],
        ], ['nik.digits' => 'NIK terdiri dari 16 angka.']);
        $this->pengajuan->simpanIdentitas($p, $request->input('nik'), $request->file('ktp_photo'), $request->file('selfie'), $request->boolean('liveness_passed'));

        return $this->balas($p);
    }

    /** POST /mitra/application/portfolio: langkah 3, tepat 6 foto JPG. */
    public function portofolio(Request $request): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $request->validate(['photos' => ['required', 'array', 'size:'.LayananPengajuan::JUMLAH_FOTO], 'photos.*' => ['required', 'file', 'max:10240']],
            ['photos.required' => 'Pilih 6 foto terbaik.', 'photos.size' => 'Pilih tepat 6 foto terbaik.']);
        foreach ($request->file('photos') as $f) {
            if (! in_array(strtolower($f->getMimeType() ?? ''), ['image/jpeg', 'image/pjpeg'], true)) {
                throw new GalatApi('bukan_jpg', 'Foto harus JPG. Foto HEIC diubah ke JPG otomatis di aplikasi.', 422);
            }
        }
        $this->pengajuan->simpanPortofolio($p, $request->file('photos'));

        return $this->balas($p);
    }

    public function tambahAlat(Request $request): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $data = $request->validate([
            'type' => ['required', Rule::in(['kamera', 'lensa', 'flash', 'cadangan'])],
            'brand_model' => ['required', 'string', 'max:100'],
            'megapixel' => ['nullable', 'integer', 'min:1', 'max:200'],
            'photo' => self::FOTO,
            'serial_photo' => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:10240'],
        ]);
        $this->pengajuan->tambahAlat($p, collect($data)->only(['type', 'brand_model', 'megapixel'])->all(), $request->file('photo'), $request->file('serial_photo'));

        return $this->balas($p);
    }

    public function hapusAlat(Request $request, int $alat): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $this->pengajuan->hapusAlat($p, $alat);

        return $this->balas($p);
    }

    public function tentang(Request $request): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $data = $request->validate([
            'bio' => ['required', 'string', 'max:300'],
            'experience_years' => ['required', 'integer', 'min:0', 'max:60'],
            'style' => ['nullable', 'string', 'max:100'],
        ], ['bio.max' => 'Tentang saya maksimal 300 karakter.']);
        $this->pengajuan->simpanTentang($p, $data);

        return $this->balas($p);
    }

    public function buatAlbum(Request $request): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $data = $request->validate([
            'title' => ['required', 'string', 'max:100'],
            'category_id' => ['required', 'exists:categories,id'],
            'location' => ['nullable', 'string', 'max:100'],
        ]);
        $this->pengajuan->buatAlbum($p, $data);

        return $this->balas($p);
    }

    public function tambahFoto(Request $request, int $album): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $request->validate(['photos' => ['required', 'array', 'min:1', 'max:30'], 'photos.*' => self::FOTO]);
        $this->pengajuan->tambahFotoAlbum($p, $album, $request->file('photos'));

        return $this->balas($p);
    }

    public function hapusFoto(Request $request, int $album, int $foto): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $this->pengajuan->hapusFotoAlbum($p, $album, $foto);

        return $this->balas($p);
    }

    /** PUT /mitra/bank: rekening setelah disetujui, wajib sebelum tampil. */
    public function rekening(Request $request): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $data = $request->validate([
            'bank_code' => ['required', 'string', 'max:20'],
            'account_number' => ['required', 'digits_between:6,20'],
            'holder_name' => ['required', 'string', 'max:100'],
        ], ['account_number.digits_between' => 'Nomor rekening terdiri dari 6 sampai 20 angka.']);
        $this->pengajuan->simpanRekening($p, $data);

        return $this->balas($p);
    }

    public function kirim(Request $request): PengajuanResource
    {
        $p = $this->pengajuan->drafUntuk($request->user());
        $request->validate(['agree_terms' => ['accepted'], 'own_camera' => ['accepted']], [
            'agree_terms.accepted' => 'Centang Syarat Mitra Fotografer dulu.',
            'own_camera.accepted' => 'Centang pernyataan kamera DSLR atau mirrorless milik sendiri.',
        ]);
        $this->pengajuan->kirim($p);

        return $this->balas($p);
    }

    private function balas(Photographer $p): PengajuanResource
    {
        return new PengajuanResource($p->fresh(['identity', 'services.photoType', 'equipment', 'albums.photos', 'bankAccount']));
    }
}
