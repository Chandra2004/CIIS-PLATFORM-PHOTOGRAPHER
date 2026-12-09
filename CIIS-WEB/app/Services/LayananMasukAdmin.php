<?php

namespace App\Services;

use App\Models\ActivityLog;
use App\Models\Admin;
use BaconQrCode\Renderer\Image\SvgImageBackEnd;
use BaconQrCode\Renderer\ImageRenderer;
use BaconQrCode\Renderer\RendererStyle\RendererStyle;
use BaconQrCode\Writer;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use PragmaRX\Google2FA\Google2FA;

/** Masuk admin: password lalu Google Authenticator atau kode cadangan (ALUR 5.1 dan 5.6). Tanpa halaman daftar. */
class LayananMasukAdmin
{
    public const SALAH_MAKS = 5;

    public const KUNCI_MENIT = 30;

    public function __construct(private Google2FA $g2fa) {}

    /** Langkah 1: email dan password. Mengembalikan admin yang lolos, belum masuk penuh. */
    public function cekPassword(string $email, string $password): Admin
    {
        $admin = Admin::where('email', $email)->first();
        $this->tolakKalauDikunci($admin);
        if (! $admin || ! $admin->password || ! Hash::check($password, $admin->password)) {
            $this->catatSalah($admin);
            throw ValidationException::withMessages(['email' => 'Email atau password salah.']);
        }

        return $admin;
    }

    /** Rahasia baru untuk dipasang di Google Authenticator, beserta gambar kode QR (SVG). */
    public function rahasiaBaru(Admin $admin): array
    {
        $rahasia = $this->g2fa->generateSecretKey();
        $tautan = $this->g2fa->getQRCodeUrl('Ciis admin', $admin->email, $rahasia);
        $svg = (new Writer(new ImageRenderer(new RendererStyle(200, 0), new SvgImageBackEnd)))->writeString($tautan);

        return ['rahasia' => $rahasia, 'qr_svg' => $svg];
    }

    /** Aktifkan authenticator: kode harus cocok. Balas 10 kode cadangan polos, sekali tampil saja. */
    public function aktifkan(Admin $admin, string $rahasia, string $kode): array
    {
        if (! $this->g2fa->verifyKey($rahasia, $kode)) {
            throw ValidationException::withMessages(['kode' => 'Kode salah. Pastikan jam di HP-mu tepat, lalu coba kode terbaru.']);
        }
        $cadangan = collect(range(1, 10))->map(fn () => Str::upper(Str::random(4)).'-'.Str::upper(Str::random(4)))->all();
        $admin->forceFill(['totp_secret' => $rahasia, 'backup_codes' => array_map(fn ($k) => Hash::make($k), $cadangan)])->save();
        ActivityLog::catat($admin, 'pasang_verifikasi_2_langkah', $admin);

        return $cadangan;
    }

    /** Langkah 2: kode Google Authenticator 6 digit, atau kode cadangan sekali pakai. */
    public function cekKode(Admin $admin, string $kode): void
    {
        $this->tolakKalauDikunci($admin);
        $kode = Str::upper(trim($kode));
        if (preg_match('/^\d{6}$/', $kode) && $this->g2fa->verifyKey($admin->totp_secret, $kode)) {
            return;
        }
        foreach ($admin->backup_codes ?? [] as $i => $hash) {
            if (Hash::check($kode, $hash)) {
                $sisa = $admin->backup_codes;
                unset($sisa[$i]);
                $admin->forceFill(['backup_codes' => array_values($sisa)])->save();
                ActivityLog::catat($admin, 'masuk_dengan_kode_cadangan', $admin);

                return;
            }
        }
        $this->catatSalah($admin);
        throw ValidationException::withMessages(['kode' => 'Kode salah.']);
    }

    public function berhasilMasuk(Admin $admin): void
    {
        cache()->forget("admin_salah:{$admin->id}");
        $admin->forceFill(['last_login_at' => now()])->save();
        ActivityLog::catat($admin, 'masuk', $admin);
    }

    private function tolakKalauDikunci(?Admin $admin): void
    {
        if ($admin && $admin->locked_until && $admin->locked_until->isFuture()) {
            $menit = (int) ceil(now()->diffInMinutes($admin->locked_until));
            throw ValidationException::withMessages(['email' => "Akun dikunci karena 5 kali salah. Coba lagi dalam {$menit} menit."]);
        }
    }

    private function catatSalah(?Admin $admin): void
    {
        if (! $admin) {
            return;
        }
        $salah = (int) cache()->get("admin_salah:{$admin->id}", 0) + 1;
        cache()->put("admin_salah:{$admin->id}", $salah, now()->addMinutes(self::KUNCI_MENIT));
        if ($salah >= self::SALAH_MAKS) {
            cache()->forget("admin_salah:{$admin->id}");
            $admin->forceFill(['locked_until' => now()->addMinutes(self::KUNCI_MENIT)])->save();
            ActivityLog::catat($admin, 'akun_dikunci', $admin);
            $this->tolakKalauDikunci($admin->fresh());
        }
    }
}
