<?php

use App\Enums\StatusPengajuan;
use App\Mail\UndanganAdmin;
use App\Models\ActivityLog;
use App\Models\Admin;
use App\Models\City;
use App\Models\Photographer;
use App\Models\Role;
use App\Models\User;
use Database\Seeders\AdminSeeder;
use Database\Seeders\KatalogSeeder;
use Illuminate\Support\Facades\Mail;
use Inertia\Testing\AssertableInertia as Assert;

beforeEach(function () {
    $this->withoutVite();
    $this->seed([KatalogSeeder::class, AdminSeeder::class]);
    $this->mada = Admin::first();
    $this->peran = fn (string $nama) => Role::where('name', $nama)->value('id');
});

/** Undang admin lalu kembalikan token dari link di email. */
function undangDanAmbilToken(string $email = 'chandra@contoh.test', string $peran = 'admin_keluhan'): string
{
    Mail::fake();
    test()->actingAs(test()->mada, 'admin')->post('/admin/admin', ['nama' => 'Chandra Tri Antomo', 'email' => $email, 'peran_id' => (test()->peran)($peran)])
        ->assertRedirect()->assertSessionHas('pesan');
    $token = null;
    Mail::assertSent(UndanganAdmin::class, function (UndanganAdmin $m) use ($email, &$token) {
        $token = basename($m->link);

        return $m->hasTo($email);
    });
    auth('admin')->logout();

    return $token;
}

it('mengundang admin baru sampai membuat password lalu memasang Google Authenticator', function () {
    $token = undangDanAmbilToken();
    $baru = Admin::where('email', 'chandra@contoh.test')->first();
    expect($baru->password)->toBeNull()->and($baru->invite_token_hash)->toBe(hash('sha256', $token));

    $this->get("/admin/undangan/{$token}")->assertInertia(fn (Assert $p) => $p->component('Admin/Undangan')
        ->where('peran', 'Admin keluhan')->where('pengundang', 'Mada Akhmad Zulfi Hizaghi'));
    $this->post("/admin/undangan/{$token}/password", ['password' => 'pendek1!', 'password_confirmation' => 'pendek1!'])->assertSessionHasErrors('password');
    $this->post("/admin/undangan/{$token}/password", ['password' => 'TanpaSimbol12345', 'password_confirmation' => 'TanpaSimbol12345'])->assertSessionHasErrors('password');
    $this->post("/admin/undangan/{$token}/password", ['password' => 'Ciis-Admin-2026!', 'password_confirmation' => 'Ciis-Admin-2026!'])
        ->assertRedirect('/admin/pasang-verifikasi');

    $this->get('/admin/pasang-verifikasi')->assertInertia(fn (Assert $p) => $p->component('Admin/Pasang'));
    expect($baru->fresh()->invite_token_hash)->toBeNull();
    // Link undangan hanya bisa dipakai sekali.
    $this->get("/admin/undangan/{$token}")->assertInertia(fn (Assert $p) => $p->component('Admin/UndanganKedaluwarsa'));
});

it('menolak undangan yang lewat 48 jam dan bisa mengirim ulang', function () {
    $token = undangDanAmbilToken();
    $this->travel(49)->hours();
    $this->get("/admin/undangan/{$token}")->assertInertia(fn (Assert $p) => $p->component('Admin/UndanganKedaluwarsa'));
    $this->post("/admin/undangan/{$token}/password", ['password' => 'Ciis-Admin-2026!', 'password_confirmation' => 'Ciis-Admin-2026!'])->assertRedirect();
    expect(Admin::where('email', 'chandra@contoh.test')->value('password'))->toBeNull();

    // Sesi lama ikut habis (keluar otomatis 30 menit), jadi mulai sesi baru sebelum mengirim ulang.
    $this->flushSession();
    $this->actingAs($this->mada, 'admin')->post('/admin/admin/'.Admin::where('email', 'chandra@contoh.test')->value('id').'/undang-ulang')->assertSessionHas('pesan', 'Undangan baru dikirim ke chandra@contoh.test.');
    Mail::assertSent(UndanganAdmin::class, 2);
});

it('menampilkan halaman 403 untuk peran tanpa hak dan menyembunyikan menunya', function () {
    $keluhan = Admin::create(['name' => 'Rizal Oktavian', 'email' => 'rizal@contoh.test', 'password' => 'Ciis-Admin-2026!', 'role_id' => ($this->peran)('admin_keluhan')]);

    $this->actingAs($keluhan, 'admin')->get('/admin/admin')->assertStatus(403)
        ->assertInertia(fn (Assert $p) => $p->component('Admin/TidakPunyaAkses')->where('peran', 'Admin keluhan'));
    $this->get('/admin/verifikasi')->assertStatus(403);
    $this->get('/admin')->assertInertia(fn (Assert $p) => $p->where('admin.hak', ['keluhan', 'batal_darurat', 'bekukan']));
});

it('tidak menurunkan super admin terakhir dan tidak mengubah peran sendiri', function () {
    $this->actingAs($this->mada, 'admin');
    $this->put("/admin/admin/{$this->mada->id}/peran", ['peran_id' => ($this->peran)('admin_keluhan')])->assertSessionHas('pesan', 'Kamu tidak bisa mengubah peranmu sendiri.');

    $brian = Admin::create(['name' => 'Brian Yudha', 'email' => 'brian@contoh.test', 'password' => 'Ciis-Admin-2026!', 'role_id' => ($this->peran)('admin_verifikasi')]);
    $this->put("/admin/admin/{$brian->id}/peran", ['peran_id' => ($this->peran)('super_admin')])->assertSessionHas('pesan');
    expect($brian->fresh()->role->name)->toBe('super_admin');
    $this->get('/admin/admin')->assertInertia(fn (Assert $p) => $p->component('Admin/Admin/Daftar')->has('daftar', 2));
});

it('menyetujui beberapa pengajuan sekaligus dan melewati yang sudah diproses', function () {
    $surabaya = City::where('name', 'Surabaya')->first();
    $ids = [];
    foreach (['Alfid Prawira', 'Chandra Tri Antomo', 'Mada Akhmad'] as $i => $nama) {
        $u = User::create(['phone' => '+62812345678'.(80 + $i), 'name' => $nama]);
        $p = $u->photographer()->create(['display_name' => $nama, 'slug' => 'massal'.$i, 'application_status' => $i === 2 ? StatusPengajuan::Disetujui : StatusPengajuan::Menunggu, 'submitted_at' => now()]);
        $p->cities()->attach($surabaya);
        $ids[] = $p->id;
    }

    $this->actingAs($this->mada, 'admin')->post('/admin/verifikasi/setujui-massal', ['ids' => $ids])
        ->assertRedirect('/admin/verifikasi')->assertSessionHas('pesan', '2 pengajuan disetujui. 1 sudah diproses admin lain.');
    expect(Photographer::whereIn('id', $ids)->where('application_status', 'disetujui')->count())->toBe(3)
        ->and(ActivityLog::where('action', 'setujui_pengajuan')->count())->toBe(2);
});
