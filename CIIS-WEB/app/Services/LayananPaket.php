<?php

namespace App\Services;

use App\Exceptions\GalatApi;
use App\Models\Category;
use App\Models\Order;
use App\Models\Package;
use App\Models\Photographer;

/** Paket per kategori milik Mitra (ALUR 4.2, RULES bagian 2, API.md bagian 8). */
class LayananPaket
{
    public const MAKS_AKTIF = 3;

    public const FOTO_PER_JAM = 15;

    /**
     * Tambah atau ubah paket. Perubahan hanya berlaku untuk pesanan baru karena pesanan menyimpan salinannya.
     *
     * @param  array{category_id: int, name: string, price: int, duration_hours: int, edit_count: int, note?: string|null, is_active?: bool}  $d
     */
    public function simpan(Photographer $p, array $d, ?Package $paket = null): Package
    {
        $kategori = Category::findOrFail($d['category_id']);
        $dilayani = $p->services()->join('photo_types', 'photo_types.id', '=', 'photographer_services.photo_type_id')
            ->where('photo_types.category_id', $kategori->id)->exists();
        if (! $dilayani) {
            throw new GalatApi('kategori_tidak_dilayani', 'Tambahkan kategori ini di Layanan dan kota dulu.', 422, ['fields' => ['category_id' => ['Kategori ini belum kamu layani.']]]);
        }
        $jam = (int) $d['duration_hours'];
        if ($jam < max(1, (int) $kategori->min_duration_hours)) {
            throw new GalatApi('durasi_kurang', "{$kategori->name} minimal {$kategori->min_duration_hours} jam.", 422, ['fields' => ['duration_hours' => ["{$kategori->name} minimal {$kategori->min_duration_hours} jam."]]]);
        }
        $minFoto = self::FOTO_PER_JAM * $jam;
        if ((int) $d['edit_count'] < $minFoto) {
            throw new GalatApi('foto_edit_kurang', "Minimal {$minFoto} foto untuk {$jam} jam.", 422, ['fields' => ['edit_count' => ["Minimal {$minFoto} foto untuk {$jam} jam."]]]);
        }
        $aktif = $d['is_active'] ?? $paket?->is_active ?? true;
        if ($aktif) {
            $this->pastikanMuat($p, $kategori->id, $paket);
        }

        $isi = collect($d)->only(['category_id', 'name', 'price', 'duration_hours', 'edit_count', 'note'])->all() + [
            'is_active' => $aktif,
            // Di luar kisaran wajar tetap tampil, tapi masuk antrean Periksa paket admin.
            'review_status' => $this->diLuarKisaran($kategori, (int) $d['price']) ? 'diperiksa' : 'wajar',
            'review_note' => null,
        ];
        if ($paket) {
            $paket->update($isi);

            return $paket;
        }

        return $p->packages()->create($isi + ['sort' => $p->packages()->where('category_id', $kategori->id)->count()]);
    }

    public function aktifkan(Photographer $p, Package $paket, bool $aktif): Package
    {
        if ($aktif && ! $paket->is_active) {
            $this->pastikanMuat($p, $paket->category_id, $paket);
        }
        $paket->update(['is_active' => $aktif]);

        return $paket;
    }

    /** Paket yang pernah dipesan tidak bisa dihapus, hanya dinonaktifkan. */
    public function hapus(Package $paket): void
    {
        if (Order::where('package_id', $paket->id)->exists()) {
            throw new GalatApi('paket_pernah_dipesan', 'Paket ini pernah dipesan, jadi hanya bisa dinonaktifkan.', 409);
        }
        $paket->delete();
    }

    /** Saran harga: kisaran wajar kategori dan rata-rata harga paket aktif di kota fotografer. */
    public function saranHarga(Photographer $p, Category $kategori): array
    {
        $rata = Package::where('category_id', $kategori->id)->where('is_active', true)
            ->whereHas('photographer.cities', fn ($q) => $q->whereKey($p->home_city_id))->avg('price');

        return [
            'category' => $kategori->name,
            'min_duration_hours' => (int) $kategori->min_duration_hours,
            'price_low' => $kategori->price_low ? (int) $kategori->price_low : null,
            'price_high' => $kategori->price_high ? (int) $kategori->price_high : null,
            'city_average' => $rata ? (int) round($rata, -3) : null,
            'city' => $p->homeCity?->name,
        ];
    }

    private function pastikanMuat(Photographer $p, int $kategoriId, ?Package $kecuali): void
    {
        $jumlah = $p->packages()->where('category_id', $kategoriId)->where('is_active', true)
            ->when($kecuali, fn ($q) => $q->whereKeyNot($kecuali->id))->count();
        if ($jumlah >= self::MAKS_AKTIF) {
            throw new GalatApi('batas_paket', 'Maksimal 3 paket aktif per kategori. Nonaktifkan salah satu dulu.', 422);
        }
    }

    private function diLuarKisaran(Category $k, int $harga): bool
    {
        return ($k->price_low && $harga < $k->price_low) || ($k->price_high && $harga > $k->price_high);
    }
}
