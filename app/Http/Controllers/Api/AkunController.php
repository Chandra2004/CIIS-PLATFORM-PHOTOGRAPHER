<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\PenggunaResource;
use App\Models\EmailToken;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;

/** Profil akun sendiri (API.md bagian 2: GET dan PUT /me). */
class AkunController extends Controller
{
    public function tampil(Request $request): PenggunaResource
    {
        return new PenggunaResource($request->user()->load('photographer'));
    }

    /** Lengkapi profil: nama dan email wajib. Email baru diverifikasi lewat link, bukan kode. */
    public function ubah(Request $request): PenggunaResource
    {
        $user = $request->user();
        $data = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:100'],
            'email' => ['required', 'email:rfc', 'max:150'],
        ], [
            'name.required' => 'Nama lengkap wajib diisi.',
            'email.required' => 'Email wajib diisi.',
            'email.email' => 'Format email belum benar.',
        ]);

        $emailBerubah = $user->email !== $data['email'];
        $user->fill($data);
        if ($emailBerubah) {
            $user->email_verified_at = null;
        }
        $user->save();

        if ($emailBerubah) {
            $token = Str::random(48);
            EmailToken::create(['user_id' => $user->id, 'type' => 'verifikasi', 'token_hash' => hash('sha256', $token), 'expires_at' => now()->addDays(7)]);
            // Template email resmi dibuat di Tahap 3. Selama pengembangan, MAIL_MAILER=log mencetak isinya ke log.
            Mail::raw("Halo {$user->name}, verifikasi emailmu: ".url("/email/verifikasi/{$token}"), function ($pesan) use ($user): void {
                $pesan->to($user->email)->subject('Verifikasi email Ciis');
            });
        }

        return new PenggunaResource($user->load('photographer'));
    }
}
