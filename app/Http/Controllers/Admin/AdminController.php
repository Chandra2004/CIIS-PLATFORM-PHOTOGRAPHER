<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Mail\UndanganAdmin;
use App\Models\ActivityLog;
use App\Models\Admin;
use App\Models\Role;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Inertia\Inertia;
use Inertia\Response;

/** Admin dan peran (ALUR 5.6, layar A061 dan A062). Hanya super admin (hak 'admin'). */
class AdminController extends Controller
{
    public const BERLAKU_JAM = 48;

    public function index(Request $request): Response
    {
        $peran = $request->query('peran');
        $daftar = Admin::with('role')->when($peran, fn ($q) => $q->whereHas('role', fn ($r) => $r->where('name', $peran)))
            ->orderByRaw('password is null')->orderBy('name')->get()
            ->map(fn (Admin $a) => [
                'id' => $a->id,
                'nama' => $a->name,
                'email' => $a->email,
                'peran' => $a->role->label,
                'peran_id' => $a->role_id,
                'super' => $a->role->name === 'super_admin',
                'status' => $a->password !== null ? 'aktif' : ($a->invite_expires_at?->isFuture() ? 'diundang' : 'kedaluwarsa'),
                'terakhir' => $a->last_login_at?->locale('id')->diffForHumans(),
                'dua_langkah' => $a->totp_secret !== null,
                'saya' => $a->id === Auth::guard('admin')->id(),
            ]);

        return Inertia::render('Admin/Admin/Daftar', [
            'daftar' => $daftar,
            'peran' => Role::orderBy('id')->get(['id', 'name', 'label']),
            'filter' => $peran,
            'jumlah' => Admin::count(),
        ]);
    }

    /** Tambah admin: buat akun tanpa password, kirim email undangan berlaku 48 jam. */
    public function undang(Request $request): RedirectResponse
    {
        $d = $request->validate([
            'nama' => ['required', 'string', 'min:3', 'max:100'],
            'email' => ['required', 'email', 'max:150', Rule::unique('admins', 'email')],
            'peran_id' => ['required', 'exists:roles,id'],
        ], ['email.unique' => 'Email ini sudah terdaftar sebagai admin.', 'peran_id.required' => 'Pilih peran admin.']);

        $admin = Admin::create(['name' => $d['nama'], 'email' => strtolower($d['email']), 'role_id' => $d['peran_id'], 'invited_by' => Auth::guard('admin')->id()]);
        $this->kirim($admin);
        ActivityLog::catat(Auth::guard('admin')->user(), 'undang_admin', $admin, null, ['email' => $admin->email, 'peran' => $admin->role->label]);

        return back()->with('pesan', "Undangan dikirim ke {$admin->email}. Berlaku ".self::BERLAKU_JAM.' jam.');
    }

    /** Kirim ulang undangan yang belum diterima (link lama tidak berlaku lagi). */
    public function undangUlang(Admin $admin): RedirectResponse
    {
        if ($admin->password !== null) {
            return back()->with('pesan', 'Admin ini sudah bergabung.');
        }
        $this->kirim($admin);
        ActivityLog::catat(Auth::guard('admin')->user(), 'undang_ulang_admin', $admin);

        return back()->with('pesan', "Undangan baru dikirim ke {$admin->email}.");
    }

    /** Ubah peran. Super admin terakhir tidak bisa diturunkan, dan admin tidak bisa mengubah perannya sendiri. */
    public function ubahPeran(Request $request, Admin $admin): RedirectResponse
    {
        $d = $request->validate(['peran_id' => ['required', 'exists:roles,id']]);
        if ($admin->id === Auth::guard('admin')->id()) {
            return back()->with('pesan', 'Kamu tidak bisa mengubah peranmu sendiri.');
        }
        $super = Role::where('name', 'super_admin')->value('id');
        if ($admin->role_id === $super && (int) $d['peran_id'] !== $super && Admin::where('role_id', $super)->whereNotNull('password')->count() <= 1) {
            return back()->with('pesan', 'Harus ada minimal satu super admin.');
        }
        $sebelum = $admin->role->label;
        $admin->update(['role_id' => $d['peran_id']]);
        ActivityLog::catat(Auth::guard('admin')->user(), 'ubah_peran_admin', $admin, ['peran' => $sebelum], ['peran' => $admin->fresh()->role->label]);

        return back()->with('pesan', "Peran {$admin->name} diubah.");
    }

    private function kirim(Admin $admin): void
    {
        // Yang disimpan hanya hash token; link asli hanya ada di email.
        $token = Str::random(48);
        $admin->forceFill(['invite_token_hash' => hash('sha256', $token), 'invite_expires_at' => now()->addHours(self::BERLAKU_JAM)])->save();
        Mail::to($admin->email)->send(new UndanganAdmin($admin->load('role'), url('/admin/undangan/'.$token), Auth::guard('admin')->user()->name));
    }
}
