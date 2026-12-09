<?php

use App\Models\User;
use App\Services\Google\PemeriksaGoogle;
use App\Services\Google\PemeriksaGoogleTokeninfo;
use App\Services\LayananMasuk;
use App\Services\Otp\PengirimOtp;
use Illuminate\Support\Facades\Http;

/** Google palsu: token "sah-rizal" milik akun Google Rizal, token lain ditolak. */
class PemeriksaGoogleUji implements PemeriksaGoogle
{
    public function periksa(string $idToken): ?array
    {
        return $idToken === 'sah-rizal' ? ['sub' => 'g-rizal', 'email' => 'rizal@contoh.id', 'name' => 'Rizal'] : null;
    }
}

beforeEach(function () {
    $this->pengirim = new PengirimOtpUji;
    $this->app->instance(PengirimOtp::class, $this->pengirim);
    $this->app->instance(PemeriksaGoogle::class, new PemeriksaGoogleUji);
    $this->withHeaders(['X-Ciis-App' => 'ciis']);
});

function verifikasiDenganTiket(string $tiket, string $nomor = '081234567890')
{
    test()->postJson('/api/v1/auth/otp', ['phone' => $nomor])->assertOk();

    return test()->postJson('/api/v1/auth/verify', [
        'phone' => $nomor, 'code' => kodeTerakhir(), 'device_name' => 'Pixel 8', 'google_ticket' => $tiket,
    ]);
}

it('meminta nomor HP untuk akun Google baru, lalu menyambungkannya setelah OTP benar', function () {
    $r = $this->postJson('/api/v1/auth/google', ['id_token' => 'sah-rizal', 'device_name' => 'Pixel 8'])
        ->assertOk()->assertJsonPath('data.needs_phone', true)->assertJsonPath('data.name', 'Rizal');
    expect(User::count())->toBe(0);

    verifikasiDenganTiket($r->json('data.google_ticket'))
        ->assertOk()->assertJsonPath('data.is_new', false)->assertJsonPath('data.needs_phone', false);

    $u = User::first();
    expect($u->google_id)->toBe('g-rizal')->and($u->name)->toBe('Rizal')
        ->and($u->email)->toBe('rizal@contoh.id')->and($u->email_verified_at)->not->toBeNull();
});

it('langsung masuk kalau akun Google sudah tersambung', function () {
    User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian', 'email' => 'rizal@contoh.id', 'google_id' => 'g-rizal']);

    $this->postJson('/api/v1/auth/google', ['id_token' => 'sah-rizal', 'device_name' => 'Pixel 8'])
        ->assertOk()->assertJsonPath('data.needs_phone', false)->assertJsonPath('data.user.name', 'Rizal Oktavian')
        ->assertJsonStructure(['data' => ['token']]);
});

it('menolak token Google yang tidak sah dan tiket yang dirusak', function () {
    $this->postJson('/api/v1/auth/google', ['id_token' => 'palsu', 'device_name' => 'Pixel 8'])
        ->assertStatus(422)->assertJsonPath('error.code', 'google_tidak_sah');

    verifikasiDenganTiket('bukan-tiket')->assertStatus(422)->assertJsonPath('error.code', 'tiket_google_kedaluwarsa');
});

it('menolak tiket yang lewat 15 menit', function () {
    $tiket = $this->postJson('/api/v1/auth/google', ['id_token' => 'sah-rizal', 'device_name' => 'Pixel 8'])->json('data.google_ticket');
    $this->travel(16)->minutes();

    verifikasiDenganTiket($tiket)->assertStatus(422)->assertJsonPath('error.code', 'tiket_google_kedaluwarsa');
});

it('menolak akun Google yang sudah tersambung ke nomor lain', function () {
    User::create(['phone' => '+6281111111111', 'google_id' => 'g-rizal']);
    $tiket = app(LayananMasuk::class)->masukGoogle('sah-rizal', 'ciis', 'x');
    // Akun Google itu langsung masuk ke akun lama, jadi tiket tidak dibuat.
    expect($tiket)->toHaveKey('token');

    User::where('google_id', 'g-rizal')->update(['google_id' => null]);
    $tiket = $this->postJson('/api/v1/auth/google', ['id_token' => 'sah-rizal', 'device_name' => 'Pixel 8'])->json('data.google_ticket');
    User::where('phone', '+6281111111111')->update(['google_id' => 'g-rizal']);

    verifikasiDenganTiket($tiket)->assertStatus(409)->assertJsonPath('error.code', 'google_sudah_terhubung');
});

it('memeriksa aud dan iss token lewat tokeninfo Google', function () {
    Http::fake(['oauth2.googleapis.com/*' => Http::sequence()
        ->push(['aud' => 'id-ciis', 'iss' => 'accounts.google.com', 'exp' => time() + 600, 'sub' => '42', 'email' => 'a@b.id', 'email_verified' => 'true', 'name' => 'Mada'])
        ->push(['aud' => 'id-lain', 'iss' => 'accounts.google.com', 'exp' => time() + 600, 'sub' => '42']),
    ]);
    $p = new PemeriksaGoogleTokeninfo(['id-ciis']);

    expect($p->periksa('t1'))->toBe(['sub' => '42', 'email' => 'a@b.id', 'name' => 'Mada'])
        ->and($p->periksa('t2'))->toBeNull()
        ->and((new PemeriksaGoogleTokeninfo([]))->periksa('t3'))->toBeNull();
});
