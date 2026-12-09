<?php

namespace App\Services;

use App\Exceptions\GalatApi;
use App\Models\Device;
use App\Models\OtpRequest;
use App\Models\User;
use App\Services\Google\PemeriksaGoogle;
use App\Services\Otp\PengirimOtp;
use App\Support\NomorHp;
use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

// Masuk dan daftar dengan nomor HP + kode OTP, tanpa password (ALUR 2.2, RULES bagian 1).
class LayananMasuk
{
    public function __construct(private PengirimOtp $pengirim, private PemeriksaGoogle $google) {}

    /** Kirim kode OTP. Balasan: kapan kode habis dan kapan boleh kirim ulang. */
    public function mintaKode(string $nomor, string $saluran, ?string $sidikPerangkat, ?string $ip): array
    {
        $aturan = config('ciis.otp');
        $this->tolakKalauDikunci($nomor);

        $terakhir = OtpRequest::where('phone', $nomor)->latest('id')->first();
        if ($terakhir && $terakhir->created_at->gt(now()->subSeconds($aturan['kirim_ulang_detik']))) {
            $tunggu = (int) ceil(now()->diffInSeconds($terakhir->created_at->copy()->addSeconds($aturan['kirim_ulang_detik'])));
            throw new GalatApi('tunggu_kirim_ulang', "Tunggu {$tunggu} detik sebelum minta kode lagi.", 429, ['retry_after' => $tunggu]);
        }

        $sejamLalu = now()->subHour();
        $perNomor = OtpRequest::where('phone', $nomor)->where('created_at', '>=', $sejamLalu)->count();
        $perPerangkat = $sidikPerangkat ? OtpRequest::where('device_fingerprint', $sidikPerangkat)->where('created_at', '>=', $sejamLalu)->count() : 0;
        if ($perNomor >= $aturan['maks_per_jam'] || $perPerangkat >= $aturan['maks_per_jam']) {
            $tertua = OtpRequest::where($perNomor >= $aturan['maks_per_jam'] ? 'phone' : 'device_fingerprint', $perNomor >= $aturan['maks_per_jam'] ? $nomor : $sidikPerangkat)
                ->where('created_at', '>=', $sejamLalu)->oldest('id')->first();
            $tunggu = max(1, (int) ceil(now()->diffInSeconds($tertua->created_at->copy()->addHour())));
            throw new GalatApi('batas_kirim_kode', 'Terlalu sering minta kode. Coba lagi nanti.', 429, ['retry_after' => $tunggu]);
        }

        $demo = $this->kodeDemo($nomor);
        $kode = $demo ?? str_pad((string) random_int(0, 10 ** $aturan['digit'] - 1), $aturan['digit'], '0', STR_PAD_LEFT);
        $otp = OtpRequest::create([
            'phone' => $nomor, 'purpose' => 'masuk', 'code_hash' => Hash::make($kode), 'channel' => $saluran,
            'expires_at' => now()->addMinutes($aturan['berlaku_menit']), 'device_fingerprint' => $sidikPerangkat, 'ip' => $ip,
        ]);
        if ($demo === null) {
            $this->pengirim->kirim($nomor, $kode, $saluran);
        }

        return [
            'channel' => $saluran,
            'expires_at' => $otp->expires_at->toIso8601String(),
            'resend_at' => $otp->created_at->copy()->addSeconds($aturan['kirim_ulang_detik'])->toIso8601String(),
        ];
    }

    /** Cek kode. Benar: buat akun kalau nomor baru, catat perangkat, dan buat token 90 hari. */
    public function verifikasi(string $nomor, string $kode, string $aplikasi, string $namaPerangkat, ?string $tiketGoogle = null): array
    {
        // Tiket dibuka sebelum kode dipakai, supaya tiket rusak tidak menghabiskan kode OTP.
        $google = $tiketGoogle === null ? null : $this->bukaTiket($tiketGoogle);
        $aturan = config('ciis.otp');
        $this->tolakKalauDikunci($nomor);

        $otp = OtpRequest::where('phone', $nomor)->where('purpose', 'masuk')->whereNull('used_at')->latest('id')->first();
        if (! $otp || $otp->expires_at->isPast()) {
            throw new GalatApi('kode_kedaluwarsa', 'Kode sudah kedaluwarsa. Minta kode baru.', 422);
        }

        if (! Hash::check($kode, $otp->code_hash)) {
            $otp->increment('attempts');
            $salah = (int) Cache::get("otp_salah:{$nomor}", 0) + 1;
            Cache::put("otp_salah:{$nomor}", $salah, now()->addMinutes($aturan['kunci_menit']));
            if ($salah >= $aturan['salah_maks']) {
                $this->kunci($nomor, $aturan['kunci_menit']);
                $this->tolakKalauDikunci($nomor); // kesalahan ke-5 langsung membuka layar Akun dikunci
            }
            $sisa = $aturan['salah_maks'] - $salah;
            throw new GalatApi('kode_salah', "Kode salah. Sisa {$sisa} kali percobaan.", 422, ['remaining_attempts' => $sisa]);
        }

        return DB::transaction(function () use ($otp, $nomor, $aplikasi, $namaPerangkat, $google) {
            $otp->update(['used_at' => now()]);
            Cache::forget("otp_salah:{$nomor}");

            $user = User::firstOrCreate(['phone' => $nomor]);
            $user->forceFill(['phone_verified_at' => $user->phone_verified_at ?? now()])->save();
            if ($google !== null) {
                $this->sambungkanGoogle($user, $google);
            }

            return $this->buatSesi($user, $aplikasi, $namaPerangkat);
        });
    }

    /**
     * Lanjutkan dengan Google (ALUR 2.2). Akun Google yang sudah tersambung langsung masuk. Akun baru
     * mendapat tiket 15 menit untuk dibawa ke verifikasi nomor HP, karena nomor HP tetap wajib.
     *
     * @return array{token: string, is_new: bool, user: User}|array{needs_phone: true, google_ticket: string, name: ?string, email: ?string}
     */
    public function masukGoogle(string $idToken, string $aplikasi, string $namaPerangkat): array
    {
        $g = $this->google->periksa($idToken)
            ?? throw new GalatApi('google_tidak_sah', 'Masuk dengan Google gagal. Coba lagi atau pakai nomor HP.', 422);

        $user = User::where('google_id', $g['sub'])->first();
        if ($user !== null) {
            return DB::transaction(fn () => $this->buatSesi($user, $aplikasi, $namaPerangkat));
        }

        return [
            'needs_phone' => true,
            'google_ticket' => Crypt::encryptString(json_encode($g + ['berlaku' => now()->addMinutes(15)->timestamp])),
            'name' => $g['name'],
            'email' => $g['email'],
        ];
    }

    /** @return array{sub: string, email: ?string, name: ?string} */
    private function bukaTiket(string $tiket): array
    {
        try {
            $g = json_decode(Crypt::decryptString($tiket), true);
        } catch (DecryptException) {
            $g = null;
        }
        if (! is_array($g) || ($g['berlaku'] ?? 0) < now()->timestamp) {
            throw new GalatApi('tiket_google_kedaluwarsa', 'Waktu masuk dengan Google habis. Ulangi dari awal.', 422);
        }

        return $g;
    }

    /** Pasang akun Google ke akun nomor HP. Nama dan email dari Google dipakai kalau akun belum punya. */
    private function sambungkanGoogle(User $user, array $g): void
    {
        if ($user->google_id !== null && $user->google_id !== $g['sub']) {
            throw new GalatApi('google_lain_tersambung', 'Nomor ini sudah tersambung ke akun Google lain.', 409);
        }
        if (User::where('google_id', $g['sub'])->whereKeyNot($user->id)->exists()) {
            throw new GalatApi('google_sudah_terhubung', 'Akun Google ini sudah terhubung ke akun lain.', 409);
        }
        $isi = ['google_id' => $g['sub'], 'name' => $user->name ?? $g['name']];
        if ($user->email === null && $g['email'] !== null) {
            $isi += ['email' => $g['email'], 'email_verified_at' => now()];
        }
        $user->forceFill($isi)->save();
    }

    /** @return array{token: string, is_new: bool, user: User} */
    private function buatSesi(User $user, string $aplikasi, string $namaPerangkat): array
    {
        if ($user->status === 'dibekukan' && ($user->frozen_until === null || $user->frozen_until->isFuture())) {
            throw new GalatApi('akun_dibekukan', 'Akunmu dibekukan.', 403, ['frozen_until' => $user->frozen_until?->toIso8601String()]);
        }

        $perangkat = Device::create(['user_id' => $user->id, 'app' => $aplikasi, 'name' => $namaPerangkat, 'last_active_at' => now()]);
        $token = $user->createToken($aplikasi, ['*'], now()->addDays(config('ciis.token_berlaku_hari')));
        $token->accessToken->forceFill(['device_id' => $perangkat->id])->save();

        return [
            'token' => $token->plainTextToken,
            'is_new' => $user->name === null || $user->email === null,
            'user' => $user->fresh(),
        ];
    }

    private function tolakKalauDikunci(string $nomor): void
    {
        $sampai = Cache::get("otp_kunci:{$nomor}");
        if ($sampai && Carbon::parse($sampai)->isFuture()) {
            $tunggu = (int) ceil(now()->diffInSeconds(Carbon::parse($sampai)));
            throw new GalatApi('akun_dikunci', 'Terlalu banyak kode salah. Coba lagi nanti.', 423, ['locked_until' => Carbon::parse($sampai)->toIso8601String(), 'retry_after' => $tunggu]);
        }
    }

    private function kunci(string $nomor, int $menit): void
    {
        $sampai = now()->addMinutes($menit);
        Cache::put("otp_kunci:{$nomor}", $sampai->toIso8601String(), $sampai);
        Cache::forget("otp_salah:{$nomor}");
        User::where('phone', $nomor)->update(['locked_until' => $sampai]);
    }

    /** Kode tetap untuk nomor demo, hanya kalau APP_ENV=demo. */
    private function kodeDemo(string $nomor): ?string
    {
        foreach (array_filter(explode(',', (string) config('ciis.nomor_demo'))) as $pasangan) {
            [$n, $k] = array_pad(explode(':', trim($pasangan)), 2, null);
            if ($k && NomorHp::normalkan($n) === $nomor) {
                return $k;
            }
        }

        return null;
    }
}
