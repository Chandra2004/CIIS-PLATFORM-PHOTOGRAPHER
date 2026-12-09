<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\GalatApi;
use App\Http\Controllers\Controller;
use App\Http\Resources\PenggunaResource;
use App\Models\User;
use App\Services\LayananMasuk;
use App\Support\NomorHp;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Masuk dan daftar dengan nomor HP (API.md bagian 2). */
class AuthController extends Controller
{
    public function __construct(private LayananMasuk $masuk) {}

    public function kirimKode(Request $request): JsonResponse
    {
        $data = $request->validate([
            'phone' => ['required', 'string', 'max:20'],
            'channel' => ['sometimes', 'in:whatsapp,sms'],
            'device_fingerprint' => ['sometimes', 'nullable', 'string', 'max:100'],
            'integrity_token' => ['sometimes', 'nullable', 'string'],
        ]);

        return response()->json(['data' => $this->masuk->mintaKode(
            $this->nomor($data['phone']), $data['channel'] ?? 'whatsapp', $data['device_fingerprint'] ?? null, $request->ip(),
        )]);
    }

    public function verifikasi(Request $request): JsonResponse
    {
        $data = $request->validate([
            'phone' => ['required', 'string', 'max:20'],
            'code' => ['required', 'digits:6'],
            'device_name' => ['required', 'string', 'max:100'],
            'google_ticket' => ['sometimes', 'nullable', 'string'],
        ], ['code.digits' => 'Kode OTP terdiri dari 6 angka.']);

        return $this->sesi($this->masuk->verifikasi(
            $this->nomor($data['phone']), $data['code'], $this->aplikasi($request), $data['device_name'], $data['google_ticket'] ?? null,
        ));
    }

    /** POST /auth/google: Lanjutkan dengan Google. Akun baru wajib melengkapi nomor HP. */
    public function google(Request $request): JsonResponse
    {
        $data = $request->validate([
            'id_token' => ['required', 'string'],
            'device_name' => ['required', 'string', 'max:100'],
        ]);
        $hasil = $this->masuk->masukGoogle($data['id_token'], $this->aplikasi($request), $data['device_name']);

        return isset($hasil['needs_phone']) ? response()->json(['data' => $hasil]) : $this->sesi($hasil);
    }

    /** @param  array{token: string, is_new: bool, user: User}  $hasil */
    private function sesi(array $hasil): JsonResponse
    {
        return response()->json(['data' => [
            'token' => $hasil['token'],
            'is_new' => $hasil['is_new'],
            'needs_phone' => false,
            'user' => new PenggunaResource($hasil['user']->load('photographer')),
        ]]);
    }

    private function aplikasi(Request $request): string
    {
        $aplikasi = $request->header('X-Ciis-App');
        if (! in_array($aplikasi, ['ciis', 'mitra'], true)) {
            throw new GalatApi('aplikasi_tidak_dikenal', 'Aplikasi tidak dikenal.', 400);
        }

        return $aplikasi;
    }

    public function keluar(Request $request): JsonResponse
    {
        $token = $request->user()->currentAccessToken();
        $perangkat = $token->device_id;
        $token->delete();
        if ($perangkat) {
            $request->user()->devices()->whereKey($perangkat)->delete();
        }

        return response()->json(['data' => ['ok' => true]]);
    }

    private function nomor(string $masukan): string
    {
        return NomorHp::normalkan($masukan)
            ?? throw new GalatApi('nomor_tidak_valid', 'Nomor HP belum lengkap, minimal 10 angka.', 422, ['fields' => ['phone' => ['Nomor HP belum lengkap, minimal 10 angka.']]]);
    }
}
