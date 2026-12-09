<?php

namespace App\Exceptions;

use Exception;
use Illuminate\Http\JsonResponse;

// Galat dengan format API.md bagian 1: { "error": { "code", "message", "fields", ...tambahan } }.
// Aplikasi menampilkan kalimat dari message, tidak pernah kode angka HTTP.
class GalatApi extends Exception
{
    public function __construct(
        public readonly string $kode,
        string $pesan,
        public readonly int $status = 422,
        public readonly array $tambahan = [],
    ) {
        parent::__construct($pesan);
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => array_merge(['code' => $this->kode, 'message' => $this->getMessage(), 'fields' => (object) []], $this->tambahan)], $this->status);
    }
}
