<?php

use App\Models\Category;
use App\Models\City;
use App\Models\District;
use App\Models\Photographer;
use App\Models\User;
use Database\Seeders\KatalogSeeder;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;

beforeEach(function () {
    Storage::fake('local');
    Storage::fake('public');
    $this->seed(KatalogSeeder::class);
    $this->user = User::create(['phone' => '+6281234567891', 'name' => 'Alfid Prawira', 'email' => 'alfid@contoh.test']);
    $this->actingAs($this->user, 'sanctum');
    $this->surabaya = City::where('name', 'Surabaya')->first();
    $this->wonokromo = District::where('name', 'Wonokromo')->first();
    $this->wisuda = Category::where('name', 'Wisuda')->first();
});

function foto(string $nama = 'foto.jpg'): UploadedFile
{
    return UploadedFile::fake()->image($nama, 1200, 800);
}

function isiLangkah1(array $ubah = []): void
{
    test()->putJson('/api/v1/mitra/application/basics', $ubah + [
        'ktp_name' => 'Alfid Prawira', 'home_city_id' => test()->surabaya->id, 'district_id' => test()->wonokromo->id,
        'category_ids' => [test()->wisuda->id], 'instagram' => '@alfid',
    ])->assertOk();
}

function isiLangkah2(): void
{
    test()->postJson('/api/v1/mitra/application/identity', [
        'nik' => '3578010101990001', 'ktp_photo' => foto('ktp.jpg'), 'selfie' => foto('selfie.jpg'), 'liveness_passed' => true,
    ])->assertOk();
}

function isiLangkah3(): void
{
    test()->postJson('/api/v1/mitra/application/portfolio', ['photos' => array_map(fn ($i) => foto("k{$i}.jpg"), range(1, 6))])->assertOk();
}

function isiPengajuanLengkap(): void
{
    isiLangkah1();
    isiLangkah2();
    isiLangkah3();
}

it('membuat draf otomatis dengan 3 langkah belum lengkap', function () {
    $this->getJson('/api/v1/mitra/application')
        ->assertOk()
        ->assertJsonPath('data.status', 'draf')
        ->assertJsonPath('data.sections.basics.lengkap', false)
        ->assertJsonPath('data.sections.identity.lengkap', false)
        ->assertJsonPath('data.sections.portfolio.lengkap', false)
        ->assertJsonPath('data.checklist', null);
    expect($this->user->fresh()->photographer->slug)->toBe('alfidprawira');
});

it('menyimpan langkah 1: kategori menjadi semua jenis fotonya dan kota domisili ikut dilayani', function () {
    isiLangkah1();

    $p = $this->user->fresh()->photographer;
    expect($p->services()->count())->toBe($this->wisuda->photoTypes()->count())
        ->and($p->cities()->pluck('cities.id')->all())->toBe([$this->surabaya->id]);
    $this->getJson('/api/v1/mitra/application')->assertJsonPath('data.sections.basics.lengkap', true)
        ->assertJsonPath('data.basics.category_ids', [$this->wisuda->id])->assertJsonPath('data.basics.instagram', '@alfid');
});

it('menolak kecamatan di luar kota domisili', function () {
    $kotaLain = City::where('name', '!=', 'Surabaya')->first();
    $this->putJson('/api/v1/mitra/application/basics', [
        'ktp_name' => 'Alfid Prawira', 'home_city_id' => $kotaLain->id, 'district_id' => $this->wonokromo->id, 'category_ids' => [$this->wisuda->id],
    ])->assertStatus(422)->assertJsonPath('error.code', 'isian_salah');
});

it('menolak selfie yang belum lolos cek wajah', function () {
    $this->postJson('/api/v1/mitra/application/identity', [
        'nik' => '3578010101990001', 'ktp_photo' => foto(), 'selfie' => foto(), 'liveness_passed' => false,
    ])->assertStatus(422)->assertJsonPath('error.code', 'cek_wajah_belum_lolos');
});

it('menyimpan KTP dan selfie di disk privat dan tidak pernah mengirim NIK utuh', function () {
    isiLangkah2();

    $this->getJson('/api/v1/mitra/application')
        ->assertJsonPath('data.identity.nik_masked', '••••••••••••0001')
        ->assertJsonPath('data.sections.identity.lengkap', true)
        ->assertJsonMissing(['nik' => '3578010101990001']);
    expect(Storage::disk('local')->allFiles())->toHaveCount(2)
        ->and(Storage::disk('public')->allFiles())->toBeEmpty();
});

it('tidak meminta NIK lagi saat foto KTP diganti', function () {
    $this->postJson('/api/v1/mitra/application/identity', ['ktp_photo' => foto()])->assertStatus(422)->assertJsonPath('error.code', 'nik_wajib');
    isiLangkah2();
    $this->postJson('/api/v1/mitra/application/identity', ['ktp_photo' => foto('ktp-baru.jpg')])
        ->assertOk()->assertJsonPath('data.identity.nik_masked', '••••••••••••0001');
});

it('meminta tepat 6 foto JPG sebagai album Karya terbaik', function () {
    isiLangkah1();
    $this->postJson('/api/v1/mitra/application/portfolio', ['photos' => [foto(), foto()]])->assertStatus(422);
    $png = array_map(fn ($i) => foto("k{$i}.png"), range(1, 6));
    $this->postJson('/api/v1/mitra/application/portfolio', ['photos' => $png])->assertStatus(422)->assertJsonPath('error.code', 'bukan_jpg');

    isiLangkah3();
    // Kirim ulang mengganti isi album, bukan menambah.
    isiLangkah3();
    $album = $this->user->fresh()->photographer->albums()->sole();
    expect($album->title)->toBe('Karya terbaik')->and($album->photos()->count())->toBe(6)
        ->and($album->category_id)->toBe($this->wisuda->id)
        ->and(Storage::disk('public')->allFiles())->toHaveCount(6);
});

it('menolak kirim pengajuan yang belum lengkap dengan kalimat yang jelas', function () {
    isiLangkah1();
    $this->postJson('/api/v1/mitra/application/submit', ['agree_terms' => true, 'own_camera' => true])
        ->assertStatus(422)->assertJsonPath('error.code', 'pengajuan_belum_lengkap')
        ->assertJsonPath('error.sections.portfolio', ['Pilih 6 foto terbaik.']);
});

it('mewajibkan pernyataan kamera milik sendiri dan Syarat Mitra saat kirim', function () {
    isiPengajuanLengkap();

    $this->postJson('/api/v1/mitra/application/submit', ['agree_terms' => true])->assertStatus(422)
        ->assertJsonPath('error.fields.own_camera.0', 'Centang pernyataan kamera DSLR atau mirrorless milik sendiri.');
    $this->postJson('/api/v1/mitra/application/submit', ['own_camera' => true])->assertStatus(422);
});

it('mengirim pengajuan lengkap, lalu mengunci draf dari perubahan', function () {
    isiPengajuanLengkap();

    $this->postJson('/api/v1/mitra/application/submit', ['agree_terms' => true, 'own_camera' => true])
        ->assertOk()->assertJsonPath('data.status', 'menunggu');
    expect($this->user->fresh()->photographer->own_camera_confirmed_at)->not->toBeNull();

    $this->putJson('/api/v1/mitra/application/basics', ['ktp_name' => 'Ubah', 'home_city_id' => $this->surabaya->id, 'district_id' => $this->wonokromo->id, 'category_ids' => [$this->wisuda->id]])
        ->assertStatus(409)->assertJsonPath('error.code', 'pengajuan_terkunci');
});

it('membuka kembali draf saat admin meminta perbaikan', function () {
    isiPengajuanLengkap();
    $this->postJson('/api/v1/mitra/application/submit', ['agree_terms' => true, 'own_camera' => true]);
    $this->user->fresh()->photographer->update(['application_status' => 'perlu_perbaikan', 'review_notes' => ['portfolio' => 'Foto kurang tajam.']]);

    $this->getJson('/api/v1/mitra/application')->assertJsonPath('data.review_notes.portfolio', 'Foto kurang tajam.');
    isiLangkah3();
});

it('menampilkan Siap terima pesanan setelah disetujui: paket dan rekening wajib', function () {
    isiPengajuanLengkap();
    $this->user->fresh()->photographer->update(['application_status' => 'disetujui']);

    $r = $this->getJson('/api/v1/mitra/application')->assertJsonPath('data.is_listed', false);
    expect(collect($r->json('data.checklist'))->where('level', 'wajib')->pluck('key')->all())->toBe(['paket', 'rekening']);

    $this->postJson('/api/v1/mitra/packages', ['category_id' => $this->wisuda->id, 'name' => 'Wisuda Kampus', 'price' => 200000, 'duration_hours' => 1, 'edit_count' => 15])->assertCreated();
    $this->putJson('/api/v1/mitra/bank', ['bank_code' => 'BCA', 'account_number' => '1234560099', 'holder_name' => 'ALFID  PRAWIRA.'])
        ->assertOk()->assertJsonPath('data.bank.account_masked', 'BCA •••• 0099')->assertJsonPath('data.bank.verified', true);

    $this->getJson('/api/v1/mitra/application')->assertJsonPath('data.is_listed', true);
    $this->putJson('/api/v1/mitra/status', ['is_online' => true])->assertOk()->assertJsonPath('data.is_online', true);
});

it('menolak rekening yang namanya tidak sama dengan KTP dan rekening sebelum disetujui', function () {
    isiPengajuanLengkap();
    $this->putJson('/api/v1/mitra/bank', ['bank_code' => 'BCA', 'account_number' => '1234560099', 'holder_name' => 'Alfid Prawira'])
        ->assertStatus(403)->assertJsonPath('error.code', 'bukan_mitra_aktif');

    $this->user->fresh()->photographer->update(['application_status' => 'disetujui']);
    $this->putJson('/api/v1/mitra/bank', ['bank_code' => 'BCA', 'account_number' => '1234560099', 'holder_name' => 'Mada Akhmad'])
        ->assertStatus(422)->assertJsonPath('error.code', 'nama_rekening_tidak_sama');
});

it('membatasi 6 album untuk Mitra Gratis setelah disetujui', function () {
    Photographer::create(['user_id' => $this->user->id, 'display_name' => 'Alfid Prawira', 'slug' => 'alfid', 'application_status' => 'disetujui']);
    foreach (range(1, 6) as $i) {
        $this->postJson('/api/v1/mitra/albums', ['title' => "Album {$i}", 'category_id' => $this->wisuda->id])->assertOk();
    }
    $this->postJson('/api/v1/mitra/albums', ['title' => 'Album 7', 'category_id' => $this->wisuda->id])->assertStatus(422)->assertJsonPath('error.code', 'batas_album');
});

it('menolak kamera di bawah 20 MP', function () {
    Photographer::create(['user_id' => $this->user->id, 'display_name' => 'Alfid Prawira', 'slug' => 'alfid', 'application_status' => 'disetujui']);
    $this->postJson('/api/v1/mitra/equipment', ['type' => 'kamera', 'brand_model' => 'Kamera saku', 'megapixel' => 12, 'photo' => foto()])
        ->assertStatus(422)->assertJsonPath('error.code', 'kamera_kurang');
});

it('memberi katalog kategori, kota, dan kecamatan tanpa token', function () {
    $this->app['auth']->forgetGuards();
    $this->getJson('/api/v1/catalog')->assertOk()
        ->assertJsonCount(6, 'data.categories')
        ->assertJsonPath('data.cities.3.name', 'Surabaya')
        ->assertJsonPath('data.cities.3.status', 'aktif');
});
