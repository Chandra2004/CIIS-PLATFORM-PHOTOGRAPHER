<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\ActivityLog;
use App\Models\Admin;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rules\Password;
use Inertia\Inertia;
use Inertia\Response;

/** Bergabung jadi admin (layar A083, A084, A087): terima undangan, buat password, lalu pasang Google Authenticator. */
class UndanganController extends Controller
{
    private function cari(string $token): ?Admin
    {
        return Admin::with('role')->where('invite_token_hash', hash('sha256', $token))->whereNull('password')->first();
    }

    public function tampil(string $token): Response
    {
        $a = $this->cari($token);
        if (! $a || $a->invite_expires_at?->isPast()) {
            return Inertia::render('Admin/UndanganKedaluwarsa');
        }

        return Inertia::render('Admin/Undangan', [
            'token' => $token,
            'pengundang' => Admin::find($a->invited_by)?->name ?? 'Super admin',
            'peran' => $a->role->label,
            'email' => $a->email,
            'berlaku' => $a->invite_expires_at->timezone('Asia/Jakarta')->translatedFormat('j M, H.i'),
        ]);
    }

    public function formPassword(string $token): Response|RedirectResponse
    {
        $a = $this->cari($token);
        if (! $a || $a->invite_expires_at?->isPast()) {
            return redirect('/admin/undangan/'.$token);
        }

        return Inertia::render('Admin/BuatPassword', ['token' => $token]);
    }

    public function simpanPassword(Request $request, string $token): RedirectResponse
    {
        $a = $this->cari($token);
        if (! $a || $a->invite_expires_at?->isPast()) {
            return redirect('/admin/undangan/'.$token);
        }
        $d = $request->validate([
            'password' => ['required', 'confirmed', Password::min(12)->letters()->numbers()->symbols()],
        ], [
            'password.required' => 'Buat password dulu.',
            'password.confirmed' => 'Ulangi password belum sama.',
            'password.min' => 'Password minimal 12 karakter.',
            'password.letters' => 'Password harus berisi huruf.',
            'password.numbers' => 'Password harus berisi angka.',
            'password.symbols' => 'Password harus berisi simbol, misalnya ! atau #.',
        ]);
        $a->forceFill(['password' => $d['password'], 'invite_token_hash' => null, 'invite_expires_at' => null])->save();
        ActivityLog::catat($a, 'terima_undangan_admin', $a);

        // Lanjut ke Pasang verifikasi 2 langkah (A085), lewat sesi tunggu yang sama dengan halaman Masuk.
        $request->session()->put('admin_tunggu_kode', $a->id);

        return redirect()->route('admin.pasang');
    }
}
