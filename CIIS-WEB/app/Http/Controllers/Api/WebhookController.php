<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\LayananPesanan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** POST /webhooks/midtrans: notifikasi pembayaran. Tanda tangan dicek, aman dikirim berulang (API.md bagian 9). */
class WebhookController extends Controller
{
    public function midtrans(Request $request, LayananPesanan $pesanan): JsonResponse
    {
        $pesanan->terimaNotifikasi($request->all());

        return response()->json(['data' => ['ok' => true]]);
    }
}
