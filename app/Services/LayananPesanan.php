<?php

namespace App\Services;

use App\Enums\StatusPesanan as S;
use App\Exceptions\GalatApi;
use App\Mail\PengingatBayar;
use App\Models\Order;
use App\Models\OrderEvent;
use App\Models\Payment;
use App\Models\Photographer;
use App\Models\Refund;
use App\Models\User;
use App\Models\Voucher;
use App\Models\VoucherUse;
use App\Services\Bayar\GerbangBayar;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

/**
 * Pesan dan bayar (ALUR 3.6 dan 3.7, RULES 2, PRD 4.9).
 * Jam ditahan 15 menit saat pesanan dibuat. Status bayar hanya dari notifikasi bertanda tangan atau dari
 * pengecekan langsung ke penyedia pembayaran, tidak dari aplikasi.
 */
class LayananPesanan
{
    public function __construct(
        private LayananJadwal $jadwal,
        private LayananCari $cari,
        private OrderStateMachine $mesin,
        private GerbangBayar $gerbang,
    ) {}

    private function aturan(string $kunci): int
    {
        return (int) config("ciis.pembayaran.{$kunci}");
    }

    /**
     * Rincian sebelum bayar: harga paket, potongan voucher, total, jatah foto edit dari paket (RULES 2).
     *
     * @param  array{photographer_id:int, package_id:int, date:string, start_time:string, voucher_code?:string}  $d
     */
    public function hitung(?User $pengguna, array $d, bool $cekJam = true): array
    {
        $p = $this->cari->dasar()->with('activePackages.category')->find($d['photographer_id'])
            ?? throw new GalatApi('fotografer_tidak_tersedia', 'Fotografer ini sedang tidak menerima pesanan.', 409);
        $paket = $p->activePackages->firstWhere('id', (int) $d['package_id'])
            ?? throw new GalatApi('paket_berubah', 'Paket ini sudah tidak tersedia. Pilih paket lain.', 409);

        $tanggal = Carbon::parse($d['date'])->startOfDay();
        if (! $this->jadwal->bolehDipilih($tanggal)) {
            throw new GalatApi('isian_salah', 'Pilih tanggal mulai besok sampai 6 bulan ke depan.', 422, ['fields' => ['date' => ['Pilih tanggal mulai besok sampai 6 bulan ke depan.']]]);
        }
        $durasi = (int) $paket->duration_hours;
        $mulai = substr($d['start_time'], 0, 5);
        if ($cekJam && ! in_array($mulai, $this->jadwal->jamMulai($p, $tanggal, $durasi), true)) {
            throw new GalatApi('jam_sudah_dipesan', 'Jam ini baru saja dipesan orang lain. Pilih jam lain.', 409);
        }

        $harga = (int) $paket->price;
        $voucher = ! empty($d['voucher_code']) ? $this->periksaVoucher($pengguna, $p, (string) $d['voucher_code'], $harga) : null;
        $potongan = $voucher?->potongan($harga) ?? 0;

        return [
            'photographer' => $p,
            'package' => $paket,
            'date' => $tanggal,
            'start_time' => $mulai,
            'end_time' => Carbon::parse($mulai)->addHours($durasi)->format('H:i'),
            'duration' => $durasi,
            'package_price' => $harga,
            'voucher' => $voucher,
            'discount' => $potongan,
            'total' => $harga - $potongan,
            'commission' => $this->komisi($p, $harga - $potongan),
            'edit_quota' => (int) $paket->edit_count,
        ];
    }

    /** Satu baris aturan batal di Ringkasan pembayaran (RULES bagian 3). */
    public function aturanBatal(Carbon $tanggal): string
    {
        $batasPenuh = $tanggal->copy()->subDays(7);
        if ($batasPenuh->isAfter(today())) {
            return 'Batal sampai '.$batasPenuh->day.' '.$batasPenuh->translatedFormat('M').', uang kembali penuh.';
        }

        return today()->diffInDays($tanggal) >= 2
            ? 'Batal 2 sampai 6 hari sebelum sesi, uang kembali 50%.'
            : 'Batal sehari sebelum sesi, uang tidak kembali.';
    }

    /**
     * Komisi Ciis: persen Gratis atau Pro dari harga paket setelah voucher fotografer, dengan batas per pesanan (RULES 106).
     *
     * @return array{rate:int, amount:int}
     */
    public function komisi(Photographer $p, int $dasar): array
    {
        $persen = $this->aturan($p->isPro() ? 'komisi_pro_persen' : 'komisi_gratis_persen');

        return ['rate' => $persen, 'amount' => min(intdiv($dasar * $persen, 100), $this->aturan('komisi_maks'))];
    }

    /** Voucher hanya berlaku untuk fotografer pembuatnya, satu per pesanan (RULES 2). */
    public function periksaVoucher(?User $pengguna, Photographer $p, string $kode, int $subtotal): Voucher
    {
        $v = Voucher::where('code', strtoupper(trim($kode)))->first();
        $tolak = fn (string $alasan, string $pesan) => throw new GalatApi('voucher_tidak_berlaku', $pesan, 409, ['reason' => $alasan]);

        if (! $v) {
            $tolak('tidak_ditemukan', 'Kode voucher tidak ditemukan.');
        }
        if ($v->photographer_id !== $p->id) {
            $tolak('fotografer_lain', 'Voucher ini hanya berlaku untuk fotografer lain.');
        }
        if ($v->valid_until->lt(today())) {
            $tolak('kedaluwarsa', 'Voucher ini sudah kedaluwarsa.');
        }
        if ($v->used_count >= $v->quota) {
            $tolak('habis', 'Kuota voucher ini sudah habis.');
        }
        if ($subtotal < $v->min_order) {
            $tolak('minimal', 'Voucher ini berlaku untuk pesanan minimal Rp'.number_format($v->min_order, 0, ',', '.').'.');
        }
        if ($pengguna && $v->one_per_customer && VoucherUse::where('voucher_id', $v->id)->where('user_id', $pengguna->id)->exists()) {
            $tolak('sudah_dipakai', 'Kamu sudah pernah memakai voucher ini.');
        }

        return $v;
    }

    /** Daftar voucher fotografer ini untuk lembar Pilih voucher (C180). Yang tidak bisa dipakai tetap tampil dengan alasannya. */
    public function daftarVoucher(?User $pengguna, Photographer $p, int $subtotal): array
    {
        return Voucher::where('photographer_id', $p->id)->where('valid_until', '>=', today())->orderByDesc('value')->get()
            ->map(function (Voucher $v) use ($pengguna, $p, $subtotal) {
                try {
                    $this->periksaVoucher($pengguna, $p, $v->code, $subtotal);
                    $alasan = null;
                } catch (GalatApi $g) {
                    $alasan = $g->getMessage();
                }

                return [
                    'code' => $v->code, 'label' => $v->label(), 'type' => $v->type, 'value' => (int) $v->value,
                    'min_order' => (int) $v->min_order, 'valid_until' => $v->valid_until->toDateString(),
                    'quota_left' => max(0, $v->quota - $v->used_count), 'discount' => $v->potongan($subtotal),
                    'usable' => $alasan === null, 'reason' => $alasan,
                ];
            })->all();
    }

    /**
     * Buat pesanan Menunggu pembayaran, tahan jam 15 menit, dan buka transaksi pembayaran.
     *
     * @param  array  $d  isian hitung() ditambah location_text, lat, lng, note, portfolio_allowed
     */
    public function buat(User $pengguna, array $d): Order
    {
        $this->tolakKalauDijeda($pengguna);
        $metode = $this->metode($pengguna, $d['payment_method'] ?? null);
        $menunggu = Order::where('customer_id', $pengguna->id)->where('status', S::MenungguPembayaran)->where('hold_expires_at', '>', now())->get();
        if ($menunggu->count() >= $this->aturan('maks_menunggu_bayar')) {
            throw new GalatApi('batas_menunggu_bayar', 'Selesaikan pembayaran dulu. Bayar atau batalkan salah satunya.', 409, [
                'orders' => $menunggu->map(fn ($o) => $this->ringkas($o->load('photographer', 'category')))->all(),
            ]);
        }

        [$pesanan, $bayar] = DB::transaction(function () use ($pengguna, $d) {
            // Kunci baris fotografer supaya dua pelanggan tidak bisa menahan jam yang sama (PRD 4.9).
            Photographer::whereKey($d['photographer_id'])->lockForUpdate()->first();
            $h = $this->hitung($pengguna, $d);
            /** @var Photographer $p */
            $p = $h['photographer'];
            if (isset($d['lat'], $d['lng']) && ! $this->cari->terjangkau($p, (float) $d['lat'], (float) $d['lng'])) {
                throw new GalatApi('lokasi_belum_terjangkau', 'Lokasi acara di luar kota layanan fotografer ini.', 409, ['cities' => $p->cities()->pluck('name')->all()]);
            }

            $pesanan = Order::create([
                'code' => $this->kodeBaru(),
                'customer_id' => $pengguna->id,
                'photographer_id' => $p->id,
                // Salinan paket: ubah atau nonaktifkan paket tidak mengubah pesanan ini (RULES 2).
                'category_id' => $h['package']->category_id,
                'package_id' => $h['package']->id,
                'package_name' => $h['package']->name,
                'package_note' => $h['package']->note,
                'event_date' => $h['date']->toDateString(),
                'start_time' => $h['start_time'],
                'end_time' => $h['end_time'],
                'duration_hours' => $h['duration'],
                // Lokasi diketik tanpa titik peta: titik memakai area dasar fotografer.
                'location_text' => trim($d['location_text']),
                'lat' => $d['lat'] ?? $p->base_lat ?? -7.2575,
                'lng' => $d['lng'] ?? $p->base_lng ?? 112.7521,
                'note' => $d['note'] ?? null,
                'portfolio_allowed' => (bool) ($d['portfolio_allowed'] ?? true),
                'package_price' => $h['package_price'],
                'voucher_id' => $h['voucher']?->id,
                'discount' => $h['discount'],
                'total' => $h['total'],
                'commission_rate' => $h['commission']['rate'],
                'commission_amount' => $h['commission']['amount'],
                'photographer_net' => $h['total'] - $h['commission']['amount'],
                'edit_quota' => $h['edit_quota'],
                'status' => S::MenungguPembayaran,
                'hold_expires_at' => now()->addMinutes($this->aturan('tahan_menit')),
            ]);
            $this->mesin->mulai($pesanan, $pengguna->id);
            if ($h['voucher']) {
                VoucherUse::create(['voucher_id' => $h['voucher']->id, 'order_id' => $pesanan->id, 'user_id' => $pengguna->id]);
                $h['voucher']->increment('used_count');
            }
            $bayar = Payment::create([
                'payable_type' => 'order', 'payable_id' => $pesanan->id, 'midtrans_order_id' => $pesanan->code.'-1', 'amount' => $h['total'],
            ]);

            return [$pesanan, $bayar];
        });

        // Tagihan dibuat di luar transaksi database: kalau penyedia gagal, pesanan dibatalkan dan jam dilepas.
        try {
            $this->tagih($bayar, $pesanan, $metode);
        } catch (\Throwable $e) {
            $this->lepas($pesanan, S::Dibatalkan, 'sistem', ['alasan' => 'pembayaran_gagal_dibuat']);
            throw $e instanceof GalatApi ? $e : new GalatApi('pembayaran_gagal_dibuat', 'Tagihan belum bisa dibuat. Coba lagi sebentar lagi.', 502);
        }

        return $pesanan->fresh();
    }

    /** Metode pilihan pelanggan; kosong = metode terakhir, pelanggan baru QRIS (RULES 48). */
    private function metode(User $pengguna, ?string $pilihan): string
    {
        if ($pilihan !== null) {
            if (! in_array($pilihan, GerbangBayar::METODE, true)) {
                throw new GalatApi('metode_tidak_tersedia', 'Metode bayar ini belum tersedia.', 422);
            }

            return $pilihan;
        }

        return in_array($pengguna->last_payment_method, GerbangBayar::METODE, true) ? $pengguna->last_payment_method : 'qris';
    }

    private function tagih(Payment $bayar, Order $pesanan, string $metode): void
    {
        $petunjuk = $this->gerbang->buat($bayar, $pesanan, $metode);
        $bayar->update(['transaction_id' => $petunjuk['transaction_id'], 'method' => $metode, 'raw' => ['petunjuk' => $petunjuk]]);
    }

    /**
     * Ganti metode selama Menunggu pembayaran (Ganti metode, Coba metode lain): tagihan baru dengan nomor urut
     * berikutnya, lalu tagihan lama dibatalkan. Metode sama dan tagihan masih aktif: tagihan yang ada dipakai lagi.
     */
    public function gantiMetode(Order $pesanan, string $pilihan): Order
    {
        $metode = $this->metode($pesanan->customer, $pilihan);
        $pesanan = $this->sinkronkan($pesanan);
        if ($pesanan->status !== S::MenungguPembayaran) {
            throw new GalatApi('status_berubah', 'Pesanan ini sudah dibayar atau sudah tidak aktif.', 409);
        }
        $lama = $pesanan->pembayaranTerakhir();
        if ($lama?->status === 'pending' && $lama->method === $metode && isset($lama->raw['petunjuk'])) {
            return $pesanan;
        }
        $baru = Payment::create([
            'payable_type' => 'order', 'payable_id' => $pesanan->id, 'amount' => $pesanan->total,
            'midtrans_order_id' => $pesanan->code.'-'.($pesanan->payments()->count() + 1),
        ]);
        try {
            $this->tagih($baru, $pesanan, $metode);
        } catch (\Throwable $e) {
            $baru->delete();
            throw $e instanceof GalatApi ? $e : new GalatApi('pembayaran_gagal_dibuat', 'Tagihan belum bisa dibuat. Coba lagi sebentar lagi.', 502);
        }
        // Tagihan lama ditandai batal hanya kalau penyedia memastikannya. Kalau gagal, tagihan itu tetap pending
        // dan tetap dicek sinkronkan(): sempat dibayar = pesanan lunas, bayar dua kali dikembalikan (PRD 4.9).
        if ($lama?->status === 'pending' && $this->gerbang->batal($lama->midtrans_order_id)) {
            $lama->update(['status' => 'deny']);
        }

        return $pesanan->fresh();
    }

    /** Notifikasi dari penyedia (webhook) atau hasil pengecekan status. Aman dikirim berulang (idempoten). */
    public function terimaNotifikasi(array $n, bool $sudahDipercaya = false): void
    {
        if (! $sudahDipercaya && ! $this->gerbang->tandaTanganSah($n)) {
            throw new GalatApi('tanda_tangan_salah', 'Tanda tangan notifikasi tidak sah.', 403);
        }
        $bayar = Payment::where('midtrans_order_id', $n['order_id'] ?? '')->first();
        if (! $bayar) {
            return;
        }
        if ((int) round((float) ($n['gross_amount'] ?? 0)) !== (int) $bayar->amount) {
            Log::warning('Nominal notifikasi tidak sama dengan tagihan', ['order_id' => $n['order_id'], 'gross_amount' => $n['gross_amount'] ?? null]);

            return;
        }
        $status = match ($n['transaction_status'] ?? '') {
            'capture' => ($n['fraud_status'] ?? 'accept') === 'accept' ? 'settlement' : 'deny',
            'settlement' => 'settlement',
            'pending' => 'pending',
            'expire' => 'expire',
            'refund', 'partial_refund' => 'refund',
            default => 'deny', // deny, cancel, failure
        };

        DB::transaction(function () use ($bayar, $status, $n) {
            $bayar = Payment::whereKey($bayar->id)->lockForUpdate()->first();
            if ($bayar->status === $status || $bayar->status === 'settlement') {
                return; // notifikasi ganda atau sudah lunas: tidak diproses dua kali
            }
            $bayar->update([
                'status' => $status, 'method' => $bayar->method ?? ($n['payment_type'] ?? null), 'raw' => array_merge($bayar->raw ?? [], ['notifikasi' => $n]),
                'paid_at' => $status === 'settlement' ? now() : $bayar->paid_at,
            ]);
            $pesanan = Order::whereKey($bayar->payable_id)->lockForUpdate()->first();

            if ($status === 'settlement') {
                $this->sudahDibayar($pesanan, $bayar);
                // Metode yang berhasil jadi metode terakhir, terpilih otomatis di Ringkasan berikutnya (RULES 48).
                if ($bayar->method) {
                    User::whereKey($pesanan->customer_id)->update(['last_payment_method' => $bayar->method]);
                }
            } elseif ($status === 'expire' && $pesanan->status === S::MenungguPembayaran) {
                $this->lepas($pesanan, S::Kedaluwarsa, 'sistem', ['alasan' => 'waktu_bayar_habis']);
            }
            // deny dan pending: jam tetap ditahan sampai waktu bayar habis, pelanggan boleh coba metode lain.
        });
    }

    private function sudahDibayar(Order $pesanan, Payment $bayar): void
    {
        $lunasLain = Payment::where('payable_type', 'order')->where('payable_id', $pesanan->id)->whereKeyNot($bayar->id)->where('status', 'settlement')->exists();
        if ($pesanan->status !== S::MenungguPembayaran || $lunasLain) {
            // Bayar setelah kedaluwarsa atau bayar dua kali: uang dikembalikan otomatis (PRD 4.9).
            Refund::create([
                'order_id' => $pesanan->id, 'amount' => $bayar->amount, 'method' => 'midtrans',
                'reason' => $lunasLain ? 'bayar_dua_kali' : 'bayar_setelah_kedaluwarsa',
            ]);
            $pesanan->events()->create(['status' => $pesanan->status->value, 'actor_type' => 'sistem', 'meta' => ['refund' => $lunasLain ? 'bayar_dua_kali' : 'bayar_setelah_kedaluwarsa']]);

            return;
        }

        $pesanan->loadMissing('photographer');
        if ($pesanan->photographer->booking_mode === 'manual') {
            // Konfirmasi manual: fotografer menjawab maksimal 2 jam (ALUR 3.7). Batasnya disimpan di hold_expires_at.
            $this->mesin->pindah($pesanan, S::MenungguKonfirmasi, 'sistem', null, ['payment' => $bayar->midtrans_order_id], [
                'hold_expires_at' => now()->addHours($this->aturan('konfirmasi_manual_jam')),
            ]);
        } else {
            $this->mesin->pindah($pesanan, S::Terjadwal, 'sistem', null, ['payment' => $bayar->midtrans_order_id], ['confirmed_at' => now(), 'hold_expires_at' => null]);
        }
    }

    /** Tanya status ke penyedia (untuk tombol Cek status dan saat kembali dari halaman bayar). */
    public function sinkronkan(Order $pesanan): Order
    {
        if (in_array($pesanan->status, [S::MenungguPembayaran, S::Kedaluwarsa], true)) {
            // Semua tagihan yang masih bisa dibayar, termasuk tagihan lama yang gagal dibatalkan saat ganti metode.
            foreach ($pesanan->payments()->where('status', 'pending')->orderBy('id')->get() as $bayar) {
                try {
                    $status = $this->gerbang->status($bayar->midtrans_order_id);
                } catch (\Throwable $e) {
                    report($e);
                    $status = null;
                }
                if ($status) {
                    $this->terimaNotifikasi($status, sudahDipercaya: true);
                }
            }
        }
        if ($pesanan->fresh()->status === S::MenungguPembayaran && $pesanan->hold_expires_at?->isPast()) {
            $this->lepas($pesanan->fresh(), S::Kedaluwarsa, 'sistem', ['alasan' => 'waktu_bayar_habis']);
        }

        return $pesanan->fresh();
    }

    /** Pesanan yang belum dibayar dibatalkan pelanggan (tombol Batalkan pesanan di layar Pembayaran gagal). */
    public function batalkanBelumBayar(Order $pesanan, User $pengguna): Order
    {
        if ($pesanan->status !== S::MenungguPembayaran) {
            throw new GalatApi('status_berubah', 'Pesanan ini sudah dibayar atau sudah tidak aktif.', 409);
        }

        // Tagihan yang masih aktif ikut dibatalkan supaya nomor VA atau QR-nya tidak bisa dibayar lagi.
        foreach ($pesanan->payments()->where('status', 'pending')->get() as $b) {
            $this->gerbang->batal($b->midtrans_order_id);
        }

        return $this->lepas($pesanan, S::Dibatalkan, 'pelanggan', ['alasan' => 'dibatalkan_sebelum_bayar'], $pengguna->id);
    }

    /** Fotografer menyetujui pesanan konfirmasi manual. */
    public function setujui(Order $pesanan, Photographer $p): Order
    {
        return DB::transaction(function () use ($pesanan, $p) {
            $o = Order::whereKey($pesanan->id)->lockForUpdate()->first();
            if ($o->status === S::MenungguKonfirmasi && $o->hold_expires_at?->isPast()) {
                throw new GalatApi('pesanan_kedaluwarsa', 'Pesanan ini sudah lewat batas 2 jam dan dibatalkan otomatis.', 409);
            }

            return $this->mesin->pindah($o, S::Terjadwal, 'fotografer', $p->user_id, [], ['confirmed_at' => now(), 'hold_expires_at' => null]);
        });
    }

    /** Fotografer menolak: pesanan batal dan uang pelanggan kembali penuh (ALUR 3.7). */
    public function tolak(Order $pesanan, Photographer $p, string $alasan): Order
    {
        return DB::transaction(function () use ($pesanan, $p, $alasan) {
            $o = Order::whereKey($pesanan->id)->lockForUpdate()->first();
            if ($o->status !== S::MenungguKonfirmasi) {
                throw new GalatApi('status_berubah', 'Pesanan ini sudah dijawab atau sudah tidak aktif.', 409);
            }
            $this->mesin->pindah($o, S::Dibatalkan, 'fotografer', $p->user_id, ['alasan' => $alasan], [
                'cancelled_by' => 'fotografer', 'cancel_reason' => $alasan, 'refund_rule' => 'ditolak_fotografer', 'hold_expires_at' => null,
            ]);
            Refund::create(['order_id' => $o->id, 'amount' => $o->total, 'method' => 'midtrans', 'reason' => 'ditolak_fotografer']);

            return $o;
        });
    }

    /** Dijalankan scheduler tiap menit: waktu bayar habis, dan konfirmasi manual yang tidak dijawab 2 jam. */
    public function bersihkan(): array
    {
        $hasil = ['kedaluwarsa' => 0, 'tidak_dikonfirmasi' => 0];
        // Pengingat bayar: sekali per pesanan, saat sisa waktu bayar tinggal beberapa menit.
        $pengingat = Order::with('customer', 'photographer')->where('status', S::MenungguPembayaran)->whereNull('payment_reminded_at')
            ->where('hold_expires_at', '>', now())->where('hold_expires_at', '<=', now()->addMinutes($this->aturan('pengingat_bayar_menit')))->get();
        foreach ($pengingat as $o) {
            $o->update(['payment_reminded_at' => now()]);
            if ($o->customer?->email) {
                $b = $o->pembayaranTerakhir();
                Mail::to($o->customer->email)->send(new PengingatBayar($o, $b?->status === 'pending' ? $b->method : null, $b?->raw['petunjuk'] ?? null));
            }
        }
        foreach (Order::where('status', S::MenungguPembayaran)->where('hold_expires_at', '<', now())->get() as $o) {
            // Cek dulu ke penyedia: pembayaran bisa saja sudah masuk tapi notifikasinya belum sampai.
            if ($this->sinkronkan($o)->status === S::Kedaluwarsa) {
                $hasil['kedaluwarsa']++;
            }
        }
        foreach (Order::where('status', S::MenungguKonfirmasi)->where('hold_expires_at', '<', now())->get() as $o) {
            DB::transaction(function () use ($o) {
                $this->mesin->pindah($o, S::Dibatalkan, 'sistem', null, ['alasan' => 'tidak_dikonfirmasi'], [
                    'cancelled_by' => 'sistem', 'cancel_reason' => 'Fotografer tidak menjawab dalam 2 jam', 'refund_rule' => 'tidak_dikonfirmasi', 'hold_expires_at' => null,
                ]);
                Refund::create(['order_id' => $o->id, 'amount' => $o->total, 'method' => 'midtrans', 'reason' => 'tidak_dikonfirmasi']);
            });
            $hasil['tidak_dikonfirmasi']++;
        }

        return $hasil;
    }

    /** Pesanan belum dibayar berakhir (kedaluwarsa atau dibatalkan): jam dilepas, voucher dikembalikan. */
    private function lepas(Order $pesanan, S $ke, string $aktor, array $meta, ?int $idAktor = null): Order
    {
        return DB::transaction(function () use ($pesanan, $ke, $aktor, $meta, $idAktor) {
            $o = Order::whereKey($pesanan->id)->lockForUpdate()->first();
            if ($o->status !== S::MenungguPembayaran) {
                return $o;
            }
            $this->mesin->pindah($o, $ke, $aktor, $idAktor, $meta, ['hold_expires_at' => null, 'cancelled_by' => $ke === S::Dibatalkan ? $aktor : null]);
            if ($o->voucher_id && VoucherUse::where('order_id', $o->id)->delete()) {
                Voucher::whereKey($o->voucher_id)->where('used_count', '>', 0)->decrement('used_count');
            }

            return $o;
        });
    }

    /** 3 kali kedaluwarsa dalam 24 jam: tidak bisa memesan 24 jam (RULES 2, layar C053). */
    private function tolakKalauDijeda(User $pengguna): void
    {
        $batas = $this->aturan('kedaluwarsa_maks_sehari');
        $waktu = OrderEvent::where('status', 'kedaluwarsa')->where('created_at', '>=', now()->subHours($this->aturan('jeda_jam')))
            ->whereIn('order_id', Order::where('customer_id', $pengguna->id)->select('id'))
            ->latest('created_at')->limit($batas)->pluck('created_at');
        if ($waktu->count() >= $batas) {
            $sampai = $waktu->last()->copy()->addHours($this->aturan('jeda_jam'));
            throw new GalatApi('pemesanan_dijeda', 'Pemesanan dijeda 24 jam karena 3 pesanan tidak dibayar.', 429, ['until' => $sampai->toIso8601String()]);
        }
    }

    /** Kode pesanan, contoh P-2611-0412. */
    private function kodeBaru(): string
    {
        $awal = 'P-'.now()->format('ym').'-';
        $n = Order::where('code', 'like', $awal.'%')->count() + 1;
        while (Order::where('code', $awal.str_pad((string) $n, 4, '0', STR_PAD_LEFT))->exists()) {
            $n++;
        }

        return $awal.str_pad((string) $n, 4, '0', STR_PAD_LEFT);
    }

    /** Ringkasan pendek untuk daftar (dipakai juga di galat batas_menunggu_bayar). */
    public function ringkas(Order $o): array
    {
        return [
            'code' => $o->code, 'status' => $o->status->value, 'photographer' => $o->photographer?->display_name,
            'package' => $o->package_name, 'event_date' => $o->event_date->toDateString(), 'start_time' => substr($o->start_time, 0, 5),
            'total' => (int) $o->total, 'hold_expires_at' => $o->hold_expires_at?->toIso8601String(),
            'cover_url' => $o->photographer ? $this->cari->sampul($o->photographer->loadMissing('albums.photos')) : null,
        ];
    }
}
