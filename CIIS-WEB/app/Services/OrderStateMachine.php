<?php

namespace App\Services;

use App\Enums\StatusPesanan as S;
use App\Exceptions\GalatApi;
use App\Models\Order;

/**
 * Satu-satunya tempat status pesanan berubah (RULES bagian 10 poin 3, ALUR 6.1).
 * Setiap perubahan menulis order_events: status baru, siapa pelakunya, dan keterangan.
 */
class OrderStateMachine
{
    /** Perpindahan yang boleh. Status lanjutan (hari sesi, foto) ditambah di Tahap 2. */
    private const BOLEH = [
        'menunggu_pembayaran' => ['menunggu_konfirmasi', 'terjadwal', 'kedaluwarsa', 'dibatalkan'],
        'menunggu_konfirmasi' => ['terjadwal', 'dibatalkan'],
        'terjadwal' => ['menunggu_foto', 'dibatalkan'],
    ];

    /**
     * @param  string  $aktor  pelanggan, fotografer, sistem, atau admin
     */
    public function pindah(Order $pesanan, S $ke, string $aktor, ?int $idAktor = null, array $meta = [], array $isi = []): Order
    {
        $dari = $pesanan->status->value;
        if (! in_array($ke->value, self::BOLEH[$dari] ?? [], true)) {
            throw new GalatApi('status_berubah', 'Status pesanan sudah berubah. Muat ulang halaman ini.', 409, ['status' => $dari]);
        }

        $pesanan->forceFill($isi + ['status' => $ke])->save();
        $pesanan->events()->create(['status' => $ke->value, 'actor_type' => $aktor, 'actor_id' => $idAktor, 'meta' => $meta ?: null]);

        return $pesanan;
    }

    /** Catatan pertama saat pesanan dibuat. */
    public function mulai(Order $pesanan, int $idPelanggan): void
    {
        $pesanan->events()->create(['status' => $pesanan->status->value, 'actor_type' => 'pelanggan', 'actor_id' => $idPelanggan]);
    }
}
