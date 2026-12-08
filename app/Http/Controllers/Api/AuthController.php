<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\GalatApi;
use App\Http\Controllers\Controller;
use App\Http\Resources\PenggunaResource;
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
        ], ['code.digits' => 'Kode OTP terdiri dari 6 angka.']);
        $aplikasi = $request->header('X-Ciis-App');
        if (! in_array($aplikasi, ['ciis', 'mitra'], true)) {
            throw new GalatApi('aplikasi_tidak_dikenal', 'Aplikasi tidak dikenal.', 400);
        }

        $hasil = $this->masuk->verifikasi($this->nomor($data['phone']), $data['code'], $aplikasi, $data['device_name']);

        return response()->json(['data' => [
            'token' => $hasil['token'],
            'is_new' => $hasil['is_new'],
            'user' => new PenggunaResource($hasil['user']->load('photographer')),
        ]]);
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
