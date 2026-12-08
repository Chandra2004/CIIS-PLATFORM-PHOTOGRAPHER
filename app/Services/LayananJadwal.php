<?php

namespace App\Services;

use App\Models\Photographer;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;

/**
 * Jam kosong fotografer (RULES 2): jam kerja per hari, tanggal diblokir, dan pesanan yang memakai jadwal
 * ditambah jeda antar sesi. Semua jam dihitung dalam menit sejak 00.00.
 *
 * Supaya pencarian tidak query per fotografer, relasi availabilityRules, blockedDates, dan orders boleh dimuat
 * lebih dulu (lihat muatUntukTanggal). Kalau belum dimuat, relasi diambil langsung dari database.
 */
class LayananJadwal
{
    public const MAKS_JAM = 8;

    /** Tanggal paling cepat besok dan paling lambat 6 bulan ke depan (RULES 2). */
    public function bolehDipilih(Carbon $tanggal): bool
    {
        $t = $tanggal->copy()->startOfDay();

        return $t->gte(today()->addDay()) && $t->lte(today()->addMonthsNoOverflow(6));
    }

    /** Relasi untuk satu tanggal: dipakai saat memuat banyak fotografer sekaligus. */
    /** Seperti muatUntukTanggal, untuk banyak tanggal sekaligus (pencarian tanpa tanggal). */
    public static function muatUntukRentang(Carbon $awal, Carbon $akhir): array
    {
        $rentang = [$awal->toDateString(), $akhir->toDateString()];

        return [
            'availabilityRules',
            'blockedDates' => fn ($q) => $q->whereBetween('date', $rentang),
            'orders' => fn ($q) => $q->whereBetween('event_date', $rentang)->memakaiJadwal(),
        ];
    }

    public static function muatUntukTanggal(Carbon $tanggal): array
    {
        $tgl = $tanggal->toDateString();

        return [
            'availabilityRules',
            'blockedDates' => fn ($q) => $q->whereDate('date', $tgl),
            'orders' => fn ($q) => $q->whereDate('event_date', $tgl)->memakaiJadwal(),
        ];
    }

    /** [mulai, selesai] jam kerja di tanggal itu, atau null kalau libur atau diblokir. */
    public function jamKerja(Photographer $p, Carbon $tanggal): ?array
    {
        $diblokir = $p->relationLoaded('blockedDates')
            ? $p->blockedDates->contains(fn ($b) => $b->date->isSameDay($tanggal))
            : $p->blockedDates()->whereDate('date', $tanggal->toDateString())->exists();
        if ($diblokir) {
            return null;
        }

        $aturan = $p->relationLoaded('availabilityRules') ? $p->availabilityRules : $p->availabilityRules()->get();
        if ($aturan->isEmpty()) {
            // Fotografer yang belum mengatur jadwal memakai jam kerja bawaan setiap hari.
            return [$this->menit(config('ciis.jam_kerja_bawaan.mulai')), $this->menit(config('ciis.jam_kerja_bawaan.selesai'))];
        }
        $hari = $aturan->firstWhere('weekday', $tanggal->isoWeekday());

        return $hari ? [$this->menit($hari->start_time), $this->menit($hari->end_time)] : null;
    }

    /** Rentang yang sudah terpakai pesanan, sudah termasuk jeda sebelum dan sesudah sesi. */
    public function sibuk(Photographer $p, Carbon $tanggal): Collection
    {
        $pesanan = $p->relationLoaded('orders')
            ? $p->orders->filter(fn ($o) => $o->event_date->isSameDay($tanggal))
            : $p->orders()->whereDate('event_date', $tanggal->toDateString())->memakaiJadwal()->get();
        $jeda = (int) $p->buffer_minutes;

        return $pesanan->map(fn ($o) => [$this->menit($o->start_time) - $jeda, $this->menit($o->end_time) + $jeda])->values();
    }

    /** Jam mulai (per jam bulat) yang masih cukup untuk sesi selama $durasi jam. */
    public function jamMulai(Photographer $p, Carbon $tanggal, int $durasi): array
    {
        $kerja = $this->jamKerja($p, $tanggal);
        if (! $kerja) {
            return [];
        }
        $sibuk = $this->sibuk($p, $tanggal);
        $panjang = $durasi * 60;
        $hasil = [];
        for ($t = (int) ceil($kerja[0] / 60) * 60; $t + $panjang <= $kerja[1]; $t += 60) {
            $bentrok = $sibuk->contains(fn ($s) => $t < $s[1] && $t + $panjang > $s[0]);
            if (! $bentrok) {
                $hasil[] = $this->jam($t);
            }
        }

        return $hasil;
    }

    /** Status satu tanggal untuk kalender: kosong, hampir_penuh, penuh, libur, atau tidak_bisa (di luar rentang). */
    public function statusTanggal(Photographer $p, Carbon $tanggal): string
    {
        if (! $this->bolehDipilih($tanggal)) {
            return 'tidak_bisa';
        }
        if (! $this->jamKerja($p, $tanggal)) {
            return 'libur';
        }
        // Paket terpendek fotografer ini menentukan tanggal masih bisa dipesan atau penuh.
        $minimal = max(1, (int) $p->activePackages()->min('duration_hours'));
        if ($this->jamMulai($p, $tanggal, $minimal) === []) {
            return 'penuh';
        }

        // Hampir penuh: sisa jam kosong kurang dari durasi paket x 2 (RULES 2).
        return count($this->jamMulai($p, $tanggal, 1)) < $minimal * 2 ? 'hampir_penuh' : 'kosong';
    }

    private function menit(string $jam): int
    {
        [$j, $m] = array_map('intval', explode(':', $jam));

        return $j * 60 + $m;
    }

    private function jam(int $menit): string
    {
        return sprintf('%02d:%02d', intdiv($menit, 60), $menit % 60);
    }
}
