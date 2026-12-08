<?php

namespace App\Http\Controllers\Admin;

use App\Enums\StatusPengajuan;
use App\Http\Controllers\Controller;
use App\Models\Photographer;
use Illuminate\Support\Facades\Auth;
use Inertia\Inertia;
use Inertia\Response;

/** Beranda admin (layar A004). Kartu lain (keluhan, pesanan, peringatan) menyusul bersama fiturnya. */
class BerandaController extends Controller
{
    public function __invoke(): Response
    {
        $menunggu = Photographer::where('application_status', StatusPengajuan::Menunggu)->orderBy('submitted_at')->get();

        return Inertia::render('Admin/Beranda', [
            'sapaan' => 'Selamat '.match (true) {
                now('Asia/Jakarta')->hour < 11 => 'pagi', now('Asia/Jakarta')->hour < 15 => 'siang', now('Asia/Jakarta')->hour < 19 => 'sore', default => 'malam'
            }.', '.explode(' ', Auth::guard('admin')->user()->name)[0],
            'tanggal' => now('Asia/Jakarta')->translatedFormat('l, j F Y'),
            'pengajuan_menunggu' => $menunggu->count(),
            'terlama_jam' => $menunggu->first()?->submitted_at ? (int) $menunggu->first()->submitted_at->diffInHours(now()) : null,
            'fotografer_aktif' => Photographer::where('application_status', StatusPengajuan::Disetujui)->count(),
            'perlu_tindakan' => $menunggu->take(5)->map(fn ($p) => [
                'id' => $p->id,
                'nama' => $p->display_name,
                'masuk' => $p->submitted_at?->timezone('Asia/Jakarta')->translatedFormat('j M, H.i'),
                'sisa_jam' => max(0, 48 - (int) $p->submitted_at?->diffInHours(now())),
            ]),
        ]);
    }
}
