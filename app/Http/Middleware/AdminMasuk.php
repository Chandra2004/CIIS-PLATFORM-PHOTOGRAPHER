<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

/** Website admin: wajib masuk dengan guard admin, dan keluar otomatis setelah 30 menit tidak aktif (RULES 1). */
class AdminMasuk
{
    public const BATAS_DIAM_MENIT = 30;

    public function handle(Request $request, Closure $next, ?string $hak = null): Response
    {
        $admin = Auth::guard('admin')->user();
        if (! $admin) {
            return redirect()->route('admin.masuk');
        }
        $terakhir = $request->session()->get('admin_aktif_terakhir');
        if ($terakhir && $terakhir->diffInMinutes(now()) >= self::BATAS_DIAM_MENIT) {
            Auth::guard('admin')->logout();
            $request->session()->invalidate();

            return redirect()->route('admin.masuk')->with('pesan', 'Sesi berakhir karena 30 menit tidak aktif. Silakan masuk lagi.');
        }
        $request->session()->put('admin_aktif_terakhir', now());
        if ($hak && ! $admin->punyaHak($hak)) {
            abort(403, 'Halaman ini di luar hak aksesmu.');
        }

        return $next($request);
    }
}
