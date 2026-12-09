<?php

namespace App\Services\Google;

use Illuminate\Support\Facades\Http;

/**
 * Memeriksa ID token lewat endpoint tokeninfo Google. Token sah kalau `aud` sama dengan salah satu
 * Client ID di GOOGLE_CLIENT_IDS dan `iss` dari Google. Cukup untuk lalu lintas tahap demo.
 */
class PemeriksaGoogleTokeninfo implements PemeriksaGoogle
{
    /** @param  list<string>  $clientId */
    public function __construct(private array $clientId) {}

    public function periksa(string $idToken): ?array
    {
        if ($this->clientId === []) {
            return null;
        }
        $r = Http::timeout(10)->get('https://oauth2.googleapis.com/tokeninfo', ['id_token' => $idToken]);
        if (! $r->ok()) {
            return null;
        }
        $d = $r->json();
        $sah = in_array($d['aud'] ?? null, $this->clientId, true)
            && in_array($d['iss'] ?? null, ['accounts.google.com', 'https://accounts.google.com'], true)
            && (int) ($d['exp'] ?? 0) > time();

        return $sah ? [
            'sub' => (string) $d['sub'],
            'email' => ($d['email_verified'] ?? 'false') === 'true' ? ($d['email'] ?? null) : null,
            'name' => $d['name'] ?? null,
        ] : null;
    }
}
