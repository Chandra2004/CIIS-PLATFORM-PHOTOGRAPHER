<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\ActivityLog;
use App\Models\Admin;
use App\Services\LayananMasukAdmin;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Inertia\Inertia;
use Inertia\Response;

/**
 * Masuk website admin (layar A001, A002, A041, A085, A086).
 * Alur: email + password, lalu pasang Google Authenticator (pertama kali) atau isi kodenya.
 */
class MasukController extends Controller
{
    public function __construct(private LayananMasukAdmin $masuk) {}

    public function form(): Response|RedirectResponse
    {
        if (Auth::guard('admin')->check()) {
            return redirect()->route('admin.beranda');
        }

        return Inertia::render('Admin/Masuk', ['pesan' => session('pesan')]);
    }

    public function password(Request $request): RedirectResponse
    {
        $data = $request->validate(['email' => ['required', 'email'], 'password' => ['required', 'string']], [
            'email.required' => 'Email wajib diisi.', 'email.email' => 'Format email belum benar.', 'password.required' => 'Password wajib diisi.',
        ]);
        $admin = $this->masuk->cekPassword($data['email'], $data['password']);
        $request->session()->put('admin_tunggu_kode', $admin->id);

        return redirect()->route($admin->totp_secret ? 'admin.kode' : 'admin.pasang');
    }

    public function formKode(Request $request): Response|RedirectResponse
    {
        return $this->adminTunggu($request) ? Inertia::render('Admin/Kode', ['pesan' => session('pesan')]) : redirect()->route('admin.masuk');
    }

    public function kode(Request $request): RedirectResponse
    {
        $admin = $this->adminTunggu($request) ?? abort(419);
        $data = $request->validate(['kode' => ['required', 'string', 'max:12']], ['kode.required' => 'Isi kode dari Google Authenticator.']);
        $this->masuk->cekKode($admin, $data['kode']);

        return $this->masukkan($request, $admin);
    }

    public function formPasang(Request $request): Response|RedirectResponse
    {
        $admin = $this->adminTunggu($request);
        if (! $admin || $admin->totp_secret) {
            return redirect()->route('admin.masuk');
        }
        $baru = $request->session()->get('admin_rahasia_baru') ? null : $this->masuk->rahasiaBaru($admin);
        if ($baru) {
            $request->session()->put('admin_rahasia_baru', $baru);
        }
        $rahasia = $request->session()->get('admin_rahasia_baru');

        return Inertia::render('Admin/Pasang', ['qr_svg' => $rahasia['qr_svg'], 'rahasia' => $rahasia['rahasia']]);
    }

    public function pasang(Request $request): RedirectResponse
    {
        $admin = $this->adminTunggu($request);
        $rahasia = $request->session()->get('admin_rahasia_baru.rahasia');
        // Kiriman ganda (tombol tertekan dua kali, halaman dikirim ulang): authenticator sudah aktif, cukup minta kodenya.
        if (! $admin || ! $rahasia || $admin->totp_secret) {
            return redirect()->route($admin?->totp_secret ? 'admin.kode' : 'admin.masuk')
                ->with('pesan', 'Google Authenticator sudah terpasang. Masukkan kode dari aplikasinya.');
        }
        $data = $request->validate(['kode' => ['required', 'digits:6']], ['kode.digits' => 'Kode terdiri dari 6 angka.']);
        $cadangan = $this->masuk->aktifkan($admin, $rahasia, $data['kode']);
        $request->session()->forget('admin_rahasia_baru');
        $request->session()->put('admin_kode_cadangan', $cadangan);

        return redirect()->route('admin.cadangan');
    }

    /** Kode cadangan hanya ditampilkan sekali, tepat setelah authenticator dipasang. */
    public function cadangan(Request $request): Response|RedirectResponse
    {
        $kode = $request->session()->get('admin_kode_cadangan');

        return $kode && $this->adminTunggu($request) ? Inertia::render('Admin/Cadangan', ['kode' => $kode]) : redirect()->route('admin.masuk');
    }

    public function sudahDisimpan(Request $request): RedirectResponse
    {
        $admin = $this->adminTunggu($request) ?? abort(419);
        $request->session()->forget('admin_kode_cadangan');

        return $this->masukkan($request, $admin);
    }

    public function keluar(Request $request): RedirectResponse
    {
        ActivityLog::catat(Auth::guard('admin')->user(), 'keluar');
        Auth::guard('admin')->logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('admin.masuk');
    }

    private function adminTunggu(Request $request): ?Admin
    {
        $id = $request->session()->get('admin_tunggu_kode');

        return $id ? Admin::find($id) : null;
    }

    private function masukkan(Request $request, Admin $admin): RedirectResponse
    {
        $request->session()->forget('admin_tunggu_kode');
        $request->session()->regenerate();
        Auth::guard('admin')->login($admin);
        $request->session()->put('admin_aktif_terakhir', now());
        $this->masuk->berhasilMasuk($admin);

        return redirect()->intended(route('admin.beranda'));
    }
}
