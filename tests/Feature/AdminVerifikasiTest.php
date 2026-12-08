<?php

use App\Enums\StatusPengajuan;
use App\Models\ActivityLog;
use App\Models\Admin;
use App\Models\City;
use App\Models\Photographer;
use App\Models\Role;
use App\Models\User;
use Database\Seeders\AdminSeeder;
use Database\Seeders\KatalogSeeder;
use Illuminate\Support\Facades\Storage;
use Inertia\Testing\AssertableInertia as Assert;
use PragmaRX\Google2FA\Google2FA;

beforeEach(function () {
    $this->withoutVite();
    $this->seed([KatalogSeeder::class, AdminSeeder::class]);
    $this->admin = Admin::first();
    $this->admin->update(['password' => 'password-admin-uji']);
});

/** Admin yang sudah memasang Google Authenticator. */
function adminDenganAuthenticator(): string
{
    $rahasia = (new Google2FA)->generateSecretKey();
    test()->admin->forceFill(['totp_secret' => $rahasia, 'backup_codes' => [bcrypt('ABCD-EFGH')]])->save();

    return $rahasia;
}

function pengajuanMenunggu(string $kota = 'Surabaya'): Photographer
{
    $user = User::create(['phone' => '+6281234567895', 'name' => 'Alfid Prawira', 'email' => 'alfid@contoh.test']);
    $p = $user->photographer()->create(['display_name' => 'Alfid Prawira', 'slug' => 'alfidprawira', 'application_status' => StatusPengajuan::Menunggu, 'submitted_at' => now()->subHours(5)]);
    $p->cities()->attach(City::where('name', $kota)->first());
    $p->identity()->create(['nik' => '3578010101990002', 'ktp_name' => 'Alfid Prawira', 'ktp_photo_path' => 'pengajuan/ktp.jpg', 'selfie_path' => 'pengajuan/selfie.jpg', 'liveness_passed_at' => now()]);

    return $p;
}

it('meminta pasang Google Authenticator saat admin pertama kali masuk, lalu memberi 10 kode cadangan', function () {
    $this->post('/admin/masuk', ['email' => 'mada@contoh.test', 'password' => 'password-admin-uji'])->assertRedirect('/admin/pasang-verifikasi');
    $this->get('/admin/pasang-verifikasi')->assertInertia(fn (Assert $p) => $p->component('Admin/Pasang')->has('qr_svg')->has('rahasia'));
    $rahasia = session('admin_rahasia_baru.rahasia');

    $this->post('/admin/pasang-verifikasi', ['kode' => '000000'])->assertSessionHasErrors('kode');
    $this->post('/admin/pasang-verifikasi', ['kode' => (new Google2FA)->getCurrentOtp($rahasia)])->assertRedirect('/admin/kode-cadangan');
    $this->get('/admin/kode-cadangan')->assertInertia(fn (Assert $p) => $p->component('Admin/Cadangan')->has('kode', 10));
    $this->post('/admin/kode-cadangan')->assertRedirect('/admin');

    $this->assertAuthenticatedAs($this->admin->fresh(), 'admin');
    expect($this->admin->fresh()->totp_secret)->toBe($rahasia);
});

it('masuk dengan kode Google Authenticator', function () {
    $rahasia = adminDenganAuthenticator();
    $this->post('/admin/masuk', ['email' => 'mada@contoh.test', 'password' => 'password-admin-uji'])->assertRedirect('/admin/kode');
    $this->post('/admin/kode', ['kode' => (new Google2FA)->getCurrentOtp($rahasia)])->assertRedirect('/admin');
    $this->assertAuthenticated('admin');
    expect(ActivityLog::where('action', 'masuk')->exists())->toBeTrue();
});

it('menerima kode cadangan sekali saja', function () {
    adminDenganAuthenticator();
    $this->post('/admin/masuk', ['email' => 'mada@contoh.test', 'password' => 'password-admin-uji']);
    $this->post('/admin/kode', ['kode' => 'abcd-efgh'])->assertRedirect('/admin');
    expect($this->admin->fresh()->backup_codes)->toBeEmpty();
});

it('mengunci akun admin 30 menit setelah 5 kali salah', function () {
    foreach (range(1, 4) as $i) {
        $this->post('/admin/masuk', ['email' => 'mada@contoh.test', 'password' => 'salah'])->assertSessionHasErrors(['email' => 'Email atau password salah.']);
    }
    $this->post('/admin/masuk', ['email' => 'mada@contoh.test', 'password' => 'salah'])->assertSessionHasErrors('email');
    $this->post('/admin/masuk', ['email' => 'mada@contoh.test', 'password' => 'password-admin-uji'])->assertSessionHasErrors('email');
    expect($this->admin->fresh()->locked_until)->not->toBeNull();

    $this->travel(31)->minutes();
    $this->post('/admin/masuk', ['email' => 'mada@contoh.test', 'password' => 'password-admin-uji'])->assertRedirect('/admin/pasang-verifikasi');
});

it('menolak halaman admin tanpa masuk', function () {
    $this->get('/admin')->assertRedirect('/admin/masuk');
    $this->get('/admin/verifikasi')->assertRedirect('/admin/masuk');
});

it('mengeluarkan admin setelah 30 menit tidak aktif', function () {
    $this->actingAs($this->admin, 'admin')->get('/admin')->assertOk();
    $this->travel(31)->minutes();
    $this->get('/admin')->assertRedirect('/admin/masuk');
});

it('menolak admin keluhan membuka verifikasi fotografer', function () {
    $keluhan = Admin::create(['name' => 'Zulfi Hizaghi', 'email' => 'zulfi@contoh.test', 'password' => 'x', 'role_id' => Role::where('name', 'admin_keluhan')->value('id')]);
    $this->actingAs($keluhan, 'admin')->get('/admin/verifikasi')->assertForbidden();
});

it('menampilkan antrean dan detail pengajuan', function () {
    $p = pengajuanMenunggu();
    $this->actingAs($this->admin, 'admin')->get('/admin/verifikasi')
        ->assertInertia(fn (Assert $h) => $h->component('Admin/Verifikasi/Daftar')->has('daftar', 1)->where('daftar.0.nama', 'Alfid Prawira')->where('jumlah.menunggu', 1));
    $this->get("/admin/verifikasi/{$p->id}")
        ->assertInertia(fn (Assert $h) => $h->component('Admin/Verifikasi/Detail')->where('p.identity.nik', '3578 •••• •••• 0002')->where('p.identity.cek_wajah', true)->has('p.kelengkapan', 3));
});

it('hanya admin yang bisa membuka foto KTP', function () {
    Storage::fake('local');
    Storage::disk('local')->put('pengajuan/ktp.jpg', 'isi-foto');
    $p = pengajuanMenunggu();

    $this->get("/admin/verifikasi/{$p->id}/berkas/ktp")->assertRedirect('/admin/masuk');
    $this->actingAs($this->admin, 'admin')->get("/admin/verifikasi/{$p->id}/berkas/ktp")->assertOk();
});

it('menyetujui pengajuan dan mencatat log aktivitas', function () {
    $p = pengajuanMenunggu();
    $this->actingAs($this->admin, 'admin')->post("/admin/verifikasi/{$p->id}/setujui")->assertRedirect('/admin/verifikasi');

    expect($p->fresh()->application_status)->toBe(StatusPengajuan::Disetujui)
        // Belum Online sampai Mitra menambah paket dan rekening (ALUR 4.1a).
        ->and($p->fresh()->is_online)->toBeFalse();
    expect(ActivityLog::where('action', 'setujui_pengajuan')->where('subject_id', $p->id)->exists())->toBeTrue();
});

it('memasukkan ke daftar tunggu kalau kota yang dilayani belum dibuka', function () {
    $p = pengajuanMenunggu('Malang');
    $this->actingAs($this->admin, 'admin')->post("/admin/verifikasi/{$p->id}/setujui");
    expect($p->fresh()->application_status)->toBe(StatusPengajuan::DaftarTunggu);
});

it('menolak per bagian dengan alasan yang tampil di aplikasi Mitra', function () {
    $p = pengajuanMenunggu();
    $this->actingAs($this->admin, 'admin')->post("/admin/verifikasi/{$p->id}/tolak", ['alasan' => []])->assertSessionHasErrors('alasan');
    $this->post("/admin/verifikasi/{$p->id}/tolak", ['alasan' => ['portfolio' => '3 foto milik orang lain.', 'tarif' => 'bagian lama diabaikan']])->assertRedirect('/admin/verifikasi');

    $p->refresh();
    expect($p->application_status)->toBe(StatusPengajuan::PerluPerbaikan)
        ->and($p->review_notes)->toBe(['portfolio' => '3 foto milik orang lain.']);

    $this->actingAs($p->user, 'sanctum')->getJson('/api/v1/mitra/application')->assertJsonPath('data.review_notes.portfolio', '3 foto milik orang lain.');
});

it('tidak memproses ulang pengajuan yang sudah diputuskan admin lain', function () {
    $p = pengajuanMenunggu();
    $p->update(['application_status' => StatusPengajuan::Disetujui]);
    $this->actingAs($this->admin, 'admin')->post("/admin/verifikasi/{$p->id}/tolak", ['alasan' => ['identity' => 'Foto buram.']])
        ->assertSessionHas('pesan', 'Pengajuan ini sudah diproses admin lain.');
    expect($p->fresh()->application_status)->toBe(StatusPengajuan::Disetujui);
});

it('tidak error saat formulir pasang authenticator terkirim dua kali', function () {
    $this->post('/admin/masuk', ['email' => 'mada@contoh.test', 'password' => 'password-admin-uji']);
    $this->get('/admin/pasang-verifikasi');
    $kode = (new Google2FA)->getCurrentOtp(session('admin_rahasia_baru.rahasia'));
    $this->post('/admin/pasang-verifikasi', ['kode' => $kode])->assertRedirect('/admin/kode-cadangan');

    $this->post('/admin/pasang-verifikasi', ['kode' => $kode])->assertRedirect('/admin/kode')->assertSessionHas('pesan');
});

it('menampilkan paket di luar kisaran wajar di antrean Periksa paket, lalu admin menandai wajar atau minta ubah', function () {
    $p = pengajuanMenunggu();
    $wisuda = App\Models\Category::where('name', 'Wisuda')->first();
    $mahal = $p->packages()->create(['category_id' => $wisuda->id, 'name' => 'Wisuda Mewah', 'price' => 9000000, 'duration_hours' => 1, 'edit_count' => 15, 'review_status' => 'diperiksa']);
    $aneh = $p->packages()->create(['category_id' => $wisuda->id, 'name' => 'Wisuda Murah', 'price' => 10000, 'duration_hours' => 1, 'edit_count' => 15, 'review_status' => 'diperiksa']);
    $p->packages()->create(['category_id' => $wisuda->id, 'name' => 'Wisuda Biasa', 'price' => 200000, 'duration_hours' => 1, 'edit_count' => 15]);

    $this->actingAs($this->admin, 'admin')->get('/admin/paket')
        ->assertInertia(fn (Assert $h) => $h->component('Admin/Paket')->has('daftar', 2)->where('daftar.0.nama', 'Wisuda Mewah')->where('daftar.0.fotografer', 'Alfid Prawira'));

    $this->post("/admin/paket/{$mahal->id}/wajar")->assertRedirect();
    $this->post("/admin/paket/{$aneh->id}/minta-ubah", ['alasan' => 'x'])->assertSessionHasErrors('alasan');
    $this->post("/admin/paket/{$aneh->id}/minta-ubah", ['alasan' => 'Harga terlalu murah untuk 1 jam wisuda.'])->assertRedirect();

    expect($mahal->fresh()->review_status)->toBe('wajar')
        ->and($aneh->fresh()->review_status)->toBe('minta_ubah')
        ->and($aneh->fresh()->data()['review_note'])->toBe('Harga terlalu murah untuk 1 jam wisuda.')
        ->and(ActivityLog::where('action', 'minta_ubah_paket')->exists())->toBeTrue();
    $this->get('/admin/paket')->assertInertia(fn (Assert $h) => $h->has('daftar', 0));
});

it('menolak admin keluhan membuka Periksa paket', function () {
    $keluhan = Admin::create(['name' => 'Mada Keluhan', 'email' => 'keluhan@contoh.test', 'password' => 'x', 'role_id' => Role::where('name', 'admin_keluhan')->value('id')]);
    $this->actingAs($keluhan, 'admin')->get('/admin/paket')->assertForbidden();
});
