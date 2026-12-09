<?php

namespace App\Services\Google;

/** Memeriksa ID token dari tombol Lanjutkan dengan Google. */
interface PemeriksaGoogle
{
    /**
     * @return array{sub: string, email: ?string, name: ?string}|null null kalau token tidak sah
     */
    public function periksa(string $idToken): ?array;
}
