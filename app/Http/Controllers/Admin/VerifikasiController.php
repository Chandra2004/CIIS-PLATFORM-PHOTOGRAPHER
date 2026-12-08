<?php

namespace App\Http\Controllers\Admin;

use App\Enums\StatusPengajuan;
use App\Http\Controllers\Controller;
use App\Models\ActivityLog;
use App\Models\Photographer;
use App\Services\LayananPengajuan;
use App\Support\NomorHp;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Inertia\Inertia;
use Inertia\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

/** Verifikasi fotografer (ALUR 5.3, layar A006 sampai A011). */
class VerifikasiController extends Controller
{
    private const TAB = [
        'menunggu' => [StatusPengajuan::Menunggu, StatusPengajuan::VerifikasiUlang],
        'disetujui' => [StatusPengajuan::Disetujui, StatusPengajuan::DaftarTunggu],
        'ditolak' => [StatusPengajuan::PerluPerbaikan],
    ];

    public function index(Request $request): Response
    {
        $tab = array_key_exists($request->query('tab'), self::TAB) ? $request->query('tab') : 'menunggu';
        $daftar = Photographer::with(['user:id,name', 'services.photoType.category', 'homeCity:id,name'])
            ->whereIn('application_status', self::TAB[$tab])
            ->orderBy('submitted_at')
            ->get()
            ->map(fn (Photographer $p) => [
                'id' => $p->id,
                'nama' => $p->identity?->ktp_name ?? $p->display_name,
                'kategori' => $p->services->map(fn ($l) => $l->photoType?->category?->name)->filter()->unique()->values(),
                'kota' => $p->homeCity?->name,
                'masuk' => $p->submitted_at?->timezone('Asia/Jakarta')->translatedFormat('j M, H.i'),
                'sisa_jam' => $p->submitted_at ? max(0, 48 - (int) $p->submitted_at->diffInHours(now())) : null,
                'status' => $p->application_status->value,
            ]);

        return Inertia::render('Admin/Verifikasi/Daftar', [
            'tab' => $tab,
            'daftar' => $daftar,
            'jumlah' => collect(self::TAB)->map(fn ($s) => Photographer::whereIn('application_status', $s)->count()),
        ]);
    }

    public function show(Photographer $photographer, LayananPengajuan $pengajuan): Response
    {
        $p = $photographer->load(['identity', 'user', 'services.photoType.category', 'district', 'homeCity', 'albums.photos']);
        $publik = Storage::disk('public');

        return Inertia::render('Admin/Verifikasi/Detail', [
            'p' => [
                'id' => $p->id,
                'status' => $p->application_status->value,
                'nama' => $p->identity?->ktp_name ?? $p->display_name,
                'masuk' => $p->submitted_at?->timezone('Asia/Jakarta')->translatedFormat('j M, H.i'),
                'sisa_jam' => $p->submitted_at ? max(0, 48 - (int) $p->submitted_at->diffInHours(now())) : null,
                'review_notes' => (object) ($p->review_notes ?? []),
                'kelengkapan' => $pengajuan->kelengkapan($p),
                'basics' => [
                    'kota' => $p->homeCity?->name,
                    'kecamatan' => $p->district?->name,
                    'kategori' => $p->services->map(fn ($l) => $l->photoType?->category?->name)->filter()->unique()->values(),
                    'instagram' => $p->instagram,
                    'nomor_hp' => $p->user?->phone ? NomorHp::tampil($p->user->phone) : null,
                    'email' => $p->user?->email,
                ],
                'identity' => [
                    'nik' => $p->identity?->nik ? substr($p->identity->nik, 0, 4).' •••• •••• '.substr($p->identity->nik, -4) : null,
                    'ktp_url' => $p->identity?->ktp_photo_path ? route('admin.berkas', [$p, 'ktp']) : null,
                    'selfie_url' => $p->identity?->selfie_path ? route('admin.berkas', [$p, 'selfie']) : null,
                    'cek_wajah' => $p->identity?->liveness_passed_at !== null,
                ],
                'portfolio' => [
                    'kamera_sendiri' => $p->own_camera_confirmed_at !== null,
                    'foto' => $p->albums->firstWhere('title', LayananPengajuan::ALBUM_PERTAMA)?->photos->map(fn ($f) => $publik->url($f->path))->values() ?? [],
                ],
            ],
        ]);
    }

    /** Foto KTP dan selfie hanya dibuka admin, tidak pernah lewat alamat publik. */
    public function berkas(Photographer $photographer, string $jenis): StreamedResponse
    {
        $jalur = match ($jenis) {
            'ktp' => $photographer->identity?->ktp_photo_path,
            'selfie' => $photographer->identity?->selfie_path,
            default => null,
        } ?? abort(404);

        return Storage::disk('local')->response($jalur, headers: ['Cache-Control' => 'private, no-store']);
    }

    public function setujui(Photographer $photographer): RedirectResponse
    {
        $hasil = $this->setujuiSatu($photographer->id);

        return $hasil === null
            ? back()->with('pesan', 'Pengajuan ini sudah diproses admin lain.')
            : redirect()->route('admin.verifikasi.index')->with('pesan', $hasil);
    }

    /** Aksi massal (A089): centang beberapa pengajuan, lalu Setujui. Yang sudah diproses admin lain dilewati. */
    public function setujuiMassal(Request $request): RedirectResponse
    {
        $ids = $request->validate(['ids' => ['required', 'array', 'min:1', 'max:50'], 'ids.*' => ['integer']], ['ids.required' => 'Pilih minimal satu pengajuan.'])['ids'];
        $berhasil = 0;
        foreach (array_unique($ids) as $id) {
            $berhasil += $this->setujuiSatu((int) $id) === null ? 0 : 1;
        }
        $lewat = count(array_unique($ids)) - $berhasil;

        return redirect()->route('admin.verifikasi.index')
            ->with('pesan', "{$berhasil} pengajuan disetujui.".($lewat ? " {$lewat} sudah diproses admin lain." : ''));
    }

    /** Setujui satu pengajuan. Balasan: kalimat hasil, atau null kalau sudah diproses admin lain. */
    private function setujuiSatu(int $id): ?string
    {
        return DB::transaction(function () use ($id): ?string {
            $p = Photographer::whereKey($id)->lockForUpdate()->first();
            if (! $p || ! in_array($p->application_status, self::TAB['menunggu'], true)) {
                return null;
            }
            $sebelum = $p->application_status->value;
            // Kota yang dilayani belum ada yang dibuka: masuk daftar tunggu (ALUR 4.1).
            $kotaDibuka = $p->cities()->where('status', 'aktif')->exists();
            // Belum Online: profil baru tampil setelah Mitra menambah paket dan rekening (ALUR 4.1a).
            $p->update(['application_status' => $kotaDibuka ? StatusPengajuan::Disetujui : StatusPengajuan::DaftarTunggu, 'review_notes' => null, 'is_online' => false]);
            $p->equipment()->update(['status' => 'disetujui']);
            $p->identity?->update(['reviewed_by_admin_id' => Auth::guard('admin')->id()]);
            ActivityLog::catat(Auth::guard('admin')->user(), 'setujui_pengajuan', $p, ['status' => $sebelum], ['status' => $p->application_status->value]);

            return $p->display_name.($kotaDibuka ? ' sudah disetujui.' : ' disetujui dan masuk daftar tunggu kota.');
        });
    }

    /** Tolak per bagian: alasan tiap bagian tampil di aplikasi Mitra, lalu fotografer bisa mengajukan ulang. */
    public function tolak(Request $request, Photographer $photographer): RedirectResponse
    {
        $bagian = LayananPengajuan::BAGIAN;
        $data = $request->validate([
            'alasan' => ['required', 'array', 'min:1'],
            'alasan.*' => ['required', 'string', 'min:3', 'max:200'],
        ], ['alasan.required' => 'Pilih minimal satu bagian dan tulis alasannya.', 'alasan.*.required' => 'Tulis alasan untuk bagian yang dipilih.']);
        $alasan = collect($data['alasan'])->only($bagian)->all();
        if ($alasan === []) {
            return back()->withErrors(['alasan' => 'Pilih minimal satu bagian dan tulis alasannya.']);
        }

        return DB::transaction(function () use ($photographer, $alasan): RedirectResponse {
            $p = Photographer::whereKey($photographer->id)->lockForUpdate()->firstOrFail();
            if (! in_array($p->application_status, self::TAB['menunggu'], true)) {
                return back()->with('pesan', 'Pengajuan ini sudah diproses admin lain.');
            }
            $p->update(['application_status' => StatusPengajuan::PerluPerbaikan, 'review_notes' => $alasan]);
            ActivityLog::catat(Auth::guard('admin')->user(), 'tolak_pengajuan', $p, null, ['alasan' => $alasan]);

            return redirect()->route('admin.verifikasi.index')->with('pesan', 'Pengajuan '.$p->display_name.' dikembalikan untuk diperbaiki.');
        });
    }
}
