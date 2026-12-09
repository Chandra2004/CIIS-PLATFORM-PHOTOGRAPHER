<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\ActivityLog;
use App\Models\Package;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Inertia\Inertia;
use Inertia\Response;

/** Antrean Periksa paket: harga di luar kisaran wajar kategori (ALUR 5.3). Paket tetap tampil selama diperiksa. */
class PaketController extends Controller
{
    public function index(): Response
    {
        $daftar = Package::with(['photographer:id,display_name', 'category:id,name,price_low,price_high'])
            ->where('review_status', 'diperiksa')
            ->orderBy('updated_at')
            ->get()
            ->map(fn (Package $k) => [
                'id' => $k->id,
                'nama' => $k->name,
                'fotografer' => $k->photographer?->display_name,
                'kategori' => $k->category?->name,
                'harga' => (int) $k->price,
                'kisaran' => [(int) $k->category?->price_low, (int) $k->category?->price_high],
                'jam' => (int) $k->duration_hours,
                'foto' => (int) $k->edit_count,
                'keterangan' => $k->note,
                'masuk' => $k->updated_at->timezone('Asia/Jakarta')->translatedFormat('j M, H.i'),
            ]);

        return Inertia::render('Admin/Paket', ['daftar' => $daftar]);
    }

    public function wajar(Package $package): RedirectResponse
    {
        return $this->putuskan($package, 'wajar', null, 'tandai_wajar_paket', "{$package->name} ditandai wajar.");
    }

    public function mintaUbah(Request $request, Package $package): RedirectResponse
    {
        $data = $request->validate(['alasan' => ['required', 'string', 'min:5', 'max:200']], [
            'alasan.required' => 'Tulis alasannya supaya fotografer tahu apa yang perlu diubah.',
            'alasan.min' => 'Alasan terlalu pendek.',
        ]);

        return $this->putuskan($package, 'minta_ubah', $data['alasan'], 'minta_ubah_paket', "Permintaan ubah dikirim ke {$package->photographer?->display_name}.");
    }

    private function putuskan(Package $k, string $status, ?string $alasan, string $aksi, string $pesan): RedirectResponse
    {
        if ($k->review_status !== 'diperiksa') {
            return back()->with('pesan', 'Paket ini sudah diproses admin lain.');
        }
        $k->update(['review_status' => $status, 'review_note' => $alasan]);
        ActivityLog::catat(Auth::guard('admin')->user(), $aksi, $k, ['review_status' => 'diperiksa'], ['review_status' => $status, 'review_note' => $alasan]);

        return back()->with('pesan', $pesan);
    }
}
