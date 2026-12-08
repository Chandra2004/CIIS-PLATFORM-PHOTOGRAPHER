<?php

namespace App\Http\Middleware;

use App\Enums\StatusPengajuan;
use App\Models\Photographer;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Inertia\Middleware;

class HandleInertiaRequests extends Middleware
{
    protected $rootView = 'app';

    public function version(Request $request): ?string
    {
        return parent::version($request);
    }

    /**
     * Data yang tersedia di semua halaman web.
     *
     * @return array<string, mixed>
     */
    public function share(Request $request): array
    {
        $admin = Auth::guard('admin')->user();

        return [
            ...parent::share($request),
            'admin' => $admin ? [
                'name' => $admin->name,
                'role' => $admin->role?->label,
                'initial' => mb_substr($admin->name, 0, 1),
                'hak' => $admin->role?->permissions->pluck('name')->values() ?? [],
            ] : null,
            'antrean' => $admin ? ['verifikasi' => Photographer::where('application_status', StatusPengajuan::Menunggu)->count(), 'paket' => \App\Models\Package::where('review_status', 'diperiksa')->count()] : null,
            'flash' => ['pesan' => fn () => $request->session()->get('pesan')],
        ];
    }
}
