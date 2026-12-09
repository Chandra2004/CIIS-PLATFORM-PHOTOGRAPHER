<?php

namespace App\Http\Resources;

use App\Enums\StatusPengajuan;
use App\Models\Photographer;
use App\Services\LayananPengajuan;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\Storage;

/**
 * Draf pengajuan Mitra 3 langkah dengan status dan kelengkapan per langkah (ALUR 4.1), lalu kartu Siap terima pesanan.
 * NIK dan nomor rekening tidak pernah dikirim utuh.
 *
 * @mixin Photographer
 */
class PengajuanResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $publik = Storage::disk('public');
        $id = $this->identity;
        $bank = $this->bankAccount;

        $layanan = app(LayananPengajuan::class);
        $disetujui = in_array($this->application_status, [StatusPengajuan::Disetujui, StatusPengajuan::DaftarTunggu], true);
        $album = $this->albums->firstWhere('title', LayananPengajuan::ALBUM_PERTAMA);

        return [
            'status' => $this->application_status->value,
            'submitted_at' => $this->submitted_at?->toIso8601String(),
            'review_notes' => (object) ($this->review_notes ?? []),
            'sections' => $layanan->kelengkapan($this->resource),
            'basics' => [
                'ktp_name' => $id?->ktp_name,
                'home_city_id' => $this->home_city_id,
                'district_id' => $this->district_id,
                'category_ids' => $this->services->pluck('photoType.category_id')->filter()->unique()->values(),
                'instagram' => $this->instagram,
            ],
            'identity' => [
                'nik_masked' => $id?->nik ? str_repeat('•', 12).substr($id->nik, -4) : null,
                'ktp_photo' => (bool) $id?->ktp_photo_path,
                'selfie' => (bool) $id?->selfie_path,
            ],
            'portfolio' => [
                'photos' => $album ? $album->photos->map(fn ($f) => ['id' => $f->id, 'url' => $publik->url($f->path)])->values() : [],
            ],
            // Setelah disetujui: kartu Siap terima pesanan (ALUR 4.1a).
            'checklist' => $disetujui ? $layanan->daftarSiap($this->resource) : null,
            'is_listed' => $disetujui && $layanan->kurangUntukTampil($this->resource) === [],
            'is_online' => (bool) $this->is_online,
            'bank' => [
                'account_masked' => $bank ? $bank->bank_code.' •••• '.$bank->account_last4 : null,
                'holder_name' => $bank?->holder_name,
                'verified' => (bool) $bank?->verified_at,
            ],
        ];
    }
}
