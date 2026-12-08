<?php

use App\Models\User;
use App\Services\Otp\PengirimOtp;
use Illuminate\Support\Facades\Mail;
use Laravel\Sanctum\PersonalAccessToken;

/** Pengirim palsu: menyimpan kode terakhir supaya uji bisa memakainya. */
class PengirimOtpUji implements PengirimOtp
{
    public array $terkirim = [];

    public function kirim(string $nomor, string $kode, string $saluran): void
    {
        $this->terkirim[] = compact('nomor', 'kode', 'saluran');
    }
}

beforeEach(function () {
    $this->pengirim = new PengirimOtpUji;
    $this->app->instance(PengirimOtp::class, $this->pengirim);
    $this->withHeaders(['X-Ciis-App' => 'ciis']);
});

function kodeTerakhir(): string
{
    return end(test()->pengirim->terkirim)['kode'];
}

function masuk(string $nomor = '0812 3456 7890'): array
{
    test()->postJson('/api/v1/auth/otp', ['phone' => $nomor])->assertOk();

    return test()->postJson('/api/v1/auth/verify', ['phone' => $nomor, 'code' => kodeTerakhir(), 'device_name' => 'Pixel 8'])->assertOk()->json('data');
}

it('mengirim kode 6 digit lewat WhatsApp dan menyimpan nomor dalam format +62', function () {
    $this->postJson('/api/v1/auth/otp', ['phone' => '0812-3456-7890'])
        ->assertOk()->assertJsonPath('data.channel', 'whatsapp');

    expect($this->pengirim->terkirim[0]['nomor'])->toBe('+6281234567890')
        ->and(kodeTerakhir())->toMatch('/^\d{6}$/');
    $this->assertDatabaseMissing('otp_requests', ['code_hash' => kodeTerakhir()]);
});

it('menolak nomor yang belum lengkap dengan kalimat yang bisa ditampilkan', function () {
    $this->postJson('/api/v1/auth/otp', ['phone' => '0812'])
        ->assertStatus(422)
        ->assertJsonPath('error.code', 'nomor_tidak_valid')
        ->assertJsonPath('error.message', 'Nomor HP belum lengkap, minimal 10 angka.');
});

it('menolak kirim ulang sebelum 60 detik', function () {
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890'])->assertOk();
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890'])
        ->assertStatus(429)->assertJsonPath('error.code', 'tunggu_kirim_ulang');
});

it('membatasi 5 permintaan kode per jam per nomor', function () {
    foreach (range(1, 5) as $i) {
        $this->travel(61)->seconds();
        $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890'])->assertOk();
    }
    $this->travel(61)->seconds();
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890'])
        ->assertStatus(429)->assertJsonPath('error.code', 'batas_kirim_kode');
});

it('membatasi 5 permintaan kode per jam per HP walaupun nomornya berbeda', function () {
    foreach (range(1, 5) as $i) {
        $this->postJson('/api/v1/auth/otp', ['phone' => "08123456780{$i}", 'device_fingerprint' => 'hp-sama'])->assertOk();
    }
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567899', 'device_fingerprint' => 'hp-sama'])
        ->assertStatus(429)->assertJsonPath('error.code', 'batas_kirim_kode');
});

it('membuat akun baru, token, dan perangkat saat kode benar untuk nomor baru', function () {
    $data = masuk();

    expect($data['is_new'])->toBeTrue()
        ->and($data['token'])->not->toBeEmpty()
        ->and($data['user']['phone'])->toBe('+6281234567890')
        ->and($data['user']['profile_complete'])->toBeFalse();
    $this->assertDatabaseHas('devices', ['name' => 'Pixel 8', 'app' => 'ciis']);
    $this->assertDatabaseHas('otp_requests', ['phone' => '+6281234567890']);
});

it('langsung masuk tanpa Lengkapi profil untuk nomor yang sudah punya akun', function () {
    User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian Wibowo', 'email' => 'rizal@contoh.test']);

    expect(masuk()['is_new'])->toBeFalse();
    expect(User::count())->toBe(1);
});

it('memberi token yang berlaku 90 hari', function () {
    masuk();

    $token = PersonalAccessToken::first();
    expect((int) round(now()->diffInDays($token->expires_at)))->toBe(90)
        ->and($token->device_id)->not->toBeNull();
});

it('memberi sisa percobaan saat kode salah', function () {
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890']);
    $salah = kodeTerakhir() === '000000' ? '111111' : '000000';

    $this->postJson('/api/v1/auth/verify', ['phone' => '081234567890', 'code' => $salah, 'device_name' => 'Pixel 8'])
        ->assertStatus(422)->assertJsonPath('error.code', 'kode_salah')->assertJsonPath('error.remaining_attempts', 4);
});

it('mengunci 15 menit setelah kode salah 5 kali, lalu boleh lagi', function () {
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890']);
    $salah = kodeTerakhir() === '000000' ? '111111' : '000000';
    foreach (range(1, 4) as $i) {
        $this->postJson('/api/v1/auth/verify', ['phone' => '081234567890', 'code' => $salah, 'device_name' => 'Pixel 8'])->assertStatus(422);
    }
    $this->postJson('/api/v1/auth/verify', ['phone' => '081234567890', 'code' => $salah, 'device_name' => 'Pixel 8'])
        ->assertStatus(423)->assertJsonPath('error.code', 'akun_dikunci');

    $this->postJson('/api/v1/auth/verify', ['phone' => '081234567890', 'code' => kodeTerakhir(), 'device_name' => 'Pixel 8'])
        ->assertStatus(423)->assertJsonPath('error.code', 'akun_dikunci');
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890'])->assertStatus(423);

    $this->travel(16)->minutes();
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890'])->assertOk();
});

it('menolak kode yang sudah lewat 10 menit', function () {
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890']);
    $this->travel(11)->minutes();

    $this->postJson('/api/v1/auth/verify', ['phone' => '081234567890', 'code' => kodeTerakhir(), 'device_name' => 'Pixel 8'])
        ->assertStatus(422)->assertJsonPath('error.code', 'kode_kedaluwarsa');
});

it('menolak kode yang sudah dipakai', function () {
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890']);
    $kode = kodeTerakhir();
    $this->postJson('/api/v1/auth/verify', ['phone' => '081234567890', 'code' => $kode, 'device_name' => 'Pixel 8'])->assertOk();

    $this->postJson('/api/v1/auth/verify', ['phone' => '081234567890', 'code' => $kode, 'device_name' => 'Pixel 8'])
        ->assertStatus(422)->assertJsonPath('error.code', 'kode_kedaluwarsa');
});

it('menolak akun yang dibekukan', function () {
    User::create(['phone' => '+6281234567890', 'name' => 'Rizal', 'email' => 'r@contoh.test', 'status' => 'dibekukan', 'frozen_until' => now()->addDays(10)]);

    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567890']);
    $this->postJson('/api/v1/auth/verify', ['phone' => '081234567890', 'code' => kodeTerakhir(), 'device_name' => 'Pixel 8'])
        ->assertStatus(403)->assertJsonPath('error.code', 'akun_dibekukan');
});

it('melengkapi profil dengan nama dan email wajib, lalu mengirim link verifikasi', function () {
    Mail::fake();
    $token = masuk()['token'];

    $this->withToken($token)->putJson('/api/v1/me', ['name' => '', 'email' => 'bukan-email'])
        ->assertStatus(422)->assertJsonPath('error.fields.email.0', 'Format email belum benar.');

    $this->withToken($token)->putJson('/api/v1/me', ['name' => 'Rizal Oktavian Wibowo', 'email' => 'rizal@contoh.test'])
        ->assertOk()->assertJsonPath('data.profile_complete', true)->assertJsonPath('data.email_verified', false);
    $this->assertDatabaseHas('email_tokens', ['type' => 'verifikasi']);
});

it('menolak akses tanpa token dengan kalimat Silakan masuk lagi', function () {
    $this->getJson('/api/v1/me')->assertStatus(401)->assertJsonPath('error.message', 'Silakan masuk lagi.');
});

it('keluar mencabut token dan menghapus perangkat ini', function () {
    $token = masuk()['token'];

    $this->withToken($token)->postJson('/api/v1/auth/logout')->assertOk();
    $this->assertDatabaseCount('personal_access_tokens', 0);
    $this->assertDatabaseCount('devices', 0);
});

it('menerima nomor demo dengan kode tetap hanya di lingkungan demo', function () {
    config(['ciis.nomor_demo' => '081234567899:123456']);
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567899'])->assertOk();
    expect($this->pengirim->terkirim)->toBeEmpty();
    $this->postJson('/api/v1/auth/verify', ['phone' => '081234567899', 'code' => '123456', 'device_name' => 'Pixel 8'])->assertOk();

    config(['ciis.nomor_demo' => '']);
    $this->travel(61)->seconds();
    $this->postJson('/api/v1/auth/otp', ['phone' => '081234567899'])->assertOk();
    expect($this->pengirim->terkirim)->toHaveCount(1);
});
