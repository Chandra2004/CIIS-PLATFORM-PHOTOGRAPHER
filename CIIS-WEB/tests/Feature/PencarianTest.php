<?php

use App\Models\BankAccount;
use App\Models\City;
use App\Models\District;
use App\Models\Order;
use App\Models\Photographer;
use App\Models\PhotoType;
use App\Models\User;
use Carbon\CarbonInterface;
use Database\Seeders\KatalogSeeder;
use Illuminate\Testing\TestResponse;

beforeEach(function () {
    $this->seed(KatalogSeeder::class);
    $this->surabaya = City::where('name', 'Surabaya')->first();
    $this->wisuda = PhotoType::where('name', 'Wisuda')->first();
    // Sabtu depan yang paling dekat, minimal besok.
    $this->tanggal = today()->addDay()->next(CarbonInterface::SATURDAY);
});

/** Fotografer terverifikasi di Surabaya, paket Wisuda 1 jam, rekening terverifikasi, jam kerja Sabtu 08.00 sampai 12.00. */
function fotografer(array $ubah = [], string $nama = 'Brian Yudha Alfid Prawira', int $harga = 150000): Photographer
{
    static $n = 0;
    $n++;
    $kec = District::where('name', 'Wonokromo')->first();
    $user = User::create(['phone' => '+62812345678'.str_pad((string) $n, 2, '0', STR_PAD_LEFT), 'name' => $nama]);
    $p = $user->photographer()->create($ubah + [
        'display_name' => $nama, 'slug' => 'foto'.$n, 'application_status' => 'disetujui', 'is_online' => true,
        'district_id' => $kec->id, 'base_lat' => $kec->lat, 'base_lng' => $kec->lng, 'rating_avg' => 4.5, 'rating_count' => 2,
    ]);
    $p->cities()->attach(test()->surabaya);
    $p->services()->create(['photo_type_id' => test()->wisuda->id]);
    $p->packages()->create(['category_id' => test()->wisuda->category_id, 'name' => 'Wisuda Kampus', 'price' => $harga, 'duration_hours' => 1, 'edit_count' => 15]);
    BankAccount::create(['photographer_id' => $p->id, 'bank_code' => 'BCA', 'account_number' => '1234564821', 'account_last4' => '4821',
        'holder_name' => $nama, 'name_matches_ktp' => true, 'verified_at' => now()]);
    $p->availabilityRules()->create(['weekday' => 6, 'start_time' => '08:00', 'end_time' => '12:00']);

    return $p;
}

function pesanan(Photographer $p, string $mulai, string $selesai, string $status = 'terjadwal', array $ubah = []): Order
{
    static $n = 0;
    $n++;
    $pelanggan = User::firstOrCreate(['phone' => '+6281234567890'], ['name' => 'Rizal Oktavian Wibowo']);

    return Order::create($ubah + [
        'code' => 'P-TEST-'.$n, 'customer_id' => $pelanggan->id, 'photographer_id' => $p->id, 'photo_type_id' => test()->wisuda->id,
        'event_date' => test()->tanggal->toDateString(), 'start_time' => $mulai, 'end_time' => $selesai, 'duration_hours' => 1,
        'location_text' => 'Surabaya', 'lat' => -7.25, 'lng' => 112.75, 'package_name' => 'Wisuda Kampus', 'package_price' => 150000, 'total' => 150000,
        'edit_quota' => 15, 'status' => $status,
    ]);
}

function cari(array $isi = []): TestResponse
{
    return test()->getJson('/api/v1/photographers?'.http_build_query($isi + [
        'city_id' => test()->surabaya->id, 'date' => test()->tanggal->toDateString(), 'photo_type_id' => test()->wisuda->id,
    ]));
}

it('hanya menampilkan fotografer terverifikasi, online, dan masih kosong', function () {
    $tampil = fotografer();
    fotografer(['application_status' => 'menunggu'], 'Chandra Tri Antomo');
    fotografer(['is_online' => false], 'Mada Akhmad');
    fotografer(['frozen_until' => now()->addDays(3)], 'Rizal Oktavian');

    cari()->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $tampil->id)
        ->assertJsonPath('data.0.free_times', ['08:00', '09:00', '10:00', '11:00'])
        ->assertJsonPath('meta.title', 'Wisuda di Surabaya');
});

it('menghitung jeda antar sesi saat jam sudah dipesan', function () {
    $p = fotografer(['buffer_minutes' => 60]);
    pesanan($p, '09:00', '10:00');

    // 09.00 sampai 10.00 dipesan, jeda 1 jam: 08.00 dan 10.00 ikut tertutup, tinggal 11.00.
    cari()->assertJsonPath('data.0.free_times', ['11:00']);
    $dua = $p->packages()->create(['category_id' => $this->wisuda->category_id, 'name' => 'Wisuda Puas', 'price' => 275000, 'duration_hours' => 2, 'edit_count' => 30]);
    $this->getJson("/api/v1/photographers/{$p->slug}/slots?date={$this->tanggal->toDateString()}&package_id={$dua->id}")->assertJsonPath('data', [])->assertJsonPath('meta.duration', 2);
});

it('mengabaikan pesanan yang batas bayarnya sudah habis atau dibatalkan', function () {
    $p = fotografer();
    pesanan($p, '08:00', '12:00', 'menunggu_pembayaran', ['hold_expires_at' => now()->subMinute()]);
    pesanan($p, '08:00', '12:00', 'dibatalkan');

    cari()->assertJsonCount(1, 'data');
});

it('menyembunyikan fotografer yang penuh, libur, atau memblokir tanggal itu', function () {
    $penuh = fotografer(['buffer_minutes' => 0]);
    pesanan($penuh, '08:00', '12:00');
    $blokir = fotografer([], 'Chandra Tri Antomo');
    $blokir->blockedDates()->create(['date' => $this->tanggal->toDateString()]);

    cari()->assertJsonCount(0, 'data');
    $this->getJson("/api/v1/photographers/{$penuh->slug}/availability?month={$this->tanggal->format('Y-m')}")
        ->assertJsonFragment(['date' => $this->tanggal->toDateString(), 'status' => 'penuh'])
        ->assertJsonFragment(['date' => $this->tanggal->copy()->addDay()->toDateString(), 'status' => 'libur']);
});

it('menandai tanggal hampir penuh kalau sisa jam kurang dari dua kali durasi paket', function () {
    $p = fotografer(['buffer_minutes' => 0]);
    $p->packages()->update(['duration_hours' => 2, 'edit_count' => 30]);
    pesanan($p, '08:00', '10:00');

    $this->getJson("/api/v1/photographers/{$p->slug}/availability?month={$this->tanggal->format('Y-m')}")
        ->assertJsonFragment(['date' => $this->tanggal->toDateString(), 'status' => 'hampir_penuh']);
});

it('menolak tanggal hari ini dan kota yang belum dibuka', function () {
    fotografer();
    cari(['date' => today()->toDateString()])->assertStatus(422)->assertJsonPath('error.code', 'tanggal_tidak_bisa');
    cari(['city_id' => City::where('name', 'Malang')->value('id')])->assertStatus(422)->assertJsonPath('error.code', 'kota_segera_hadir');
});

it('membetulkan kata yang salah ketik dan bisa dicari apa adanya', function () {
    fotografer();
    $isi = ['photo_type_id' => null, 'q' => 'Wisdua'];

    cari($isi)->assertJsonCount(1, 'data')->assertJsonPath('meta.corrected_from', 'Wisdua')->assertJsonPath('meta.corrected_to', 'Wisuda');
    cari($isi + ['exact' => 1])->assertJsonCount(0, 'data')->assertJsonPath('meta.corrected_from', null);
    $this->getJson('/api/v1/search/suggest?q=Wisdua')->assertJsonPath('did_you_mean', 'Wisuda');
});

it('mengurutkan, memfilter harga dan instant booking, dan memisahkan slot Disorot', function () {
    $murah = fotografer(['booking_mode' => 'manual'], 'Chandra Tri Antomo', 100000);
    $mahal = fotografer([], 'Brian Yudha Alfid Prawira', 250000);
    $pro = fotografer(['pro_until' => now()->addMonth()], 'Mada Akhmad', 175000);

    cari(['sort' => 'termurah'])->assertJsonPath('data.0.id', $murah->id)->assertJsonPath('meta.price_range', ['min' => 100000, 'max' => 250000]);
    cari(['sort' => 'termahal'])->assertJsonPath('data.0.id', $mahal->id);
    cari(['max_price' => 150000])->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $murah->id);
    cari(['instant_only' => 1])->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $mahal->id);
    // Fotografer Pro tampil di Disorot dan tidak diulang di daftar utama, tetapi tetap dihitung di total.
    cari()->assertJsonCount(1, 'featured')->assertJsonPath('featured.0.id', $pro->id)
        ->assertJsonCount(2, 'data')->assertJsonMissing(['data' => [['id' => $pro->id]]])->assertJsonPath('meta.total', 3);
});

it('membagi hasil per 20 fotografer dan menyebut halaman terakhir', function () {
    foreach (range(1, 23) as $i) {
        fotografer(nama: 'Fotografer '.$i);
    }

    $satu = cari()->assertOk()->assertJsonPath('meta.total', 23)->assertJsonPath('meta.last_page', 2)->assertJsonCount(20, 'data');
    $dua = cari(['page' => 2])->assertOk()->assertJsonPath('meta.page', 2)->assertJsonCount(3, 'data');

    $idSatu = collect($satu->json('data'))->pluck('id');
    expect(collect($dua->json('data'))->pluck('id')->intersect($idSatu))->toBeEmpty();
});

it('menampilkan profil, mencatat terakhir dilihat, dan menyembunyikan fotografer yang belum disetujui', function () {
    $p = fotografer();
    $belum = fotografer(['application_status' => 'menunggu'], 'Chandra Tri Antomo');
    $rizal = User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian Wibowo']);

    $this->actingAs($rizal, 'sanctum')->getJson("/api/v1/photographers/{$p->slug}")->assertOk()
        ->assertJsonPath('data.short_name', 'Brian Yudha A. P.')
        ->assertJsonPath('data.packages.0.category', 'Wisuda')
        ->assertJsonPath('data.packages.0.packages.0.name', 'Wisuda Kampus')
        ->assertJsonPath('data.packages.0.packages.0.edit_count', 15)
        ->assertJsonPath('data.share_url', 'https://ciis.id/'.$p->slug);
    $this->getJson("/api/v1/photographers/{$belum->slug}")->assertStatus(404)->assertJsonPath('error.code', 'tidak_ditemukan');
    $this->getJson('/api/v1/home')->assertJsonPath('data.recently_viewed.0.id', $p->id);
});

it('menyimpan favorit dan pencarian terakhir untuk pengguna yang masuk', function () {
    $p = fotografer();
    $rizal = User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian Wibowo']);
    $this->actingAs($rizal, 'sanctum');

    $this->postJson('/api/v1/me/favorites', ['photographer_id' => $p->id])->assertCreated();
    cari()->assertJsonPath('data.0.is_favorite', true);
    cari(); // pencarian sama tidak dobel
    $this->getJson('/api/v1/me/favorites')->assertJsonCount(1, 'data');
    $riwayat = $this->getJson('/api/v1/me/search-history')->assertJsonCount(1, 'data')->assertJsonPath('data.0.query', 'Wisuda');

    $this->deleteJson('/api/v1/me/search-history/'.$riwayat->json('data.0.id'))->assertOk();
    $this->deleteJson("/api/v1/me/favorites/{$p->id}")->assertOk();
    $this->getJson('/api/v1/me/favorites')->assertJsonCount(0, 'data');
    $this->getJson('/api/v1/me/search-history')->assertJsonCount(0, 'data');
});

it('membandingkan 2 sampai 3 fotografer dengan jam kosong dan kamera', function () {
    $a = fotografer();
    $b = fotografer([], 'Chandra Tri Antomo', 200000);
    $b->equipment()->create(['type' => 'kamera', 'brand_model' => 'Canon R6', 'megapixel' => 20, 'status' => 'disetujui']);

    $this->getJson("/api/v1/compare?ids={$b->id},{$a->id}&date={$this->tanggal->toDateString()}")->assertOk()
        ->assertJsonCount(2, 'data')->assertJsonPath('data.0.id', $b->id)->assertJsonPath('data.0.camera', 'Canon R6')
        ->assertJsonPath('data.1.free_times', ['08:00', '09:00', '10:00', '11:00']);
    $this->getJson("/api/v1/compare?ids={$a->id}")->assertStatus(422);
});

it('menyembunyikan fotografer tanpa paket aktif di kategori itu atau tanpa rekening terverifikasi', function () {
    $tampil = fotografer();
    fotografer([], 'Chandra Tri Antomo')->packages()->update(['is_active' => false]);
    fotografer([], 'Mada Akhmad')->bankAccount()->update(['verified_at' => null]);
    $lain = fotografer([], 'Rizal Oktavian');
    $lain->packages()->update(['category_id' => PhotoType::where('name', 'Keluarga')->value('category_id')]);

    cari()->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $tampil->id);
});

it('menampilkan harga paket termurah di kartu dan kata mulai kalau ada lebih dari satu paket', function () {
    $p = fotografer([], 'Brian Yudha Alfid Prawira', 200000);
    cari()->assertJsonPath('data.0.price', 200000)->assertJsonPath('data.0.price_is_from', false)->assertJsonPath('data.0.category', 'Wisuda');

    $p->packages()->create(['category_id' => $this->wisuda->category_id, 'name' => 'Wisuda Hemat', 'price' => 150000, 'duration_hours' => 1, 'edit_count' => 15]);
    cari()->assertJsonPath('data.0.price', 150000)->assertJsonPath('data.0.price_is_from', true);
});

it('menampilkan fotografer yang masih kosong akhir pekan ini di Beranda', function () {
    $brian = fotografer();
    $chandra = fotografer([], 'Chandra Tri Antomo');
    pesanan($chandra, '08:00', '12:00');

    $this->getJson('/api/v1/home')->assertOk()
        ->assertJsonCount(1, 'data.weekend_free')
        ->assertJsonPath('data.weekend_free.0.id', $brian->id)
        ->assertJsonPath('data.weekend_free.0.free_date', $this->tanggal->toDateString())
        ->assertJsonPath('data.weekend_free.0.free_hours', 4);

    // Paket terpendek 3 jam, sisa kosong hanya 2 jam: tidak bisa dipesan, jadi tidak tampil.
    $brian->packages()->update(['duration_hours' => 3]);
    pesanan($brian, '08:00', '10:00');
    $this->getJson('/api/v1/home')->assertJsonCount(0, 'data.weekend_free');
});

it('memuat fotografer populer per halaman untuk grid Beranda', function () {
    foreach (range(1, 7) as $i) {
        fotografer([], 'Mada Rizal '.$i);
    }

    $this->getJson('/api/v1/home')->assertJsonCount(6, 'data.popular')->assertJsonPath('data.popular_next_page', 2);
    $this->getJson('/api/v1/home/popular?page=2')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('meta.next_page', null);
});

it('mencari tanpa tanggal (Kapan saja) dan menampilkan tanggal yang masih kosong bulan ini', function () {
    $brian = fotografer();
    $libur = fotografer([], 'Chandra Tri Antomo');
    $libur->availabilityRules()->delete();
    $libur->availabilityRules()->create(['weekday' => 6, 'start_time' => '08:00', 'end_time' => '08:30']); // terlalu pendek untuk paket 1 jam

    $r = $this->getJson('/api/v1/photographers?'.http_build_query(['city_id' => $this->surabaya->id, 'photo_type_id' => $this->wisuda->id]))->assertOk()
        ->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $brian->id)
        ->assertJsonPath('meta.date', null)->assertJsonPath('meta.total', 1);
    expect($r->json('data.0.free_dates.0'))->toBe($this->tanggal->toDateString())
        ->and(count($r->json('data.0.free_dates')))->toBeGreaterThanOrEqual(4)
        ->and($r->json('data.0.free_times'))->toBe([]);
});

it('menyimpan permintaan Kabari saya sekali per kategori, kota, dan tanggal', function () {
    $this->postJson('/api/v1/availability-alerts', ['category_id' => $this->wisuda->category_id, 'city_id' => $this->surabaya->id, 'date' => $this->tanggal->toDateString()])
        ->assertUnauthorized();

    $rizal = User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian Wibowo']);
    $isi = ['category_id' => $this->wisuda->category_id, 'city_id' => $this->surabaya->id, 'date' => $this->tanggal->toDateString()];
    $this->actingAs($rizal, 'sanctum')->postJson('/api/v1/availability-alerts', $isi)->assertCreated();
    $this->postJson('/api/v1/availability-alerts', $isi)->assertCreated();
    $this->postJson('/api/v1/availability-alerts', ['date' => today()->toDateString()] + $isi)->assertStatus(422);

    expect(\Illuminate\Support\Facades\DB::table('availability_alerts')->where('user_id', $rizal->id)->count())->toBe(1);
});

it('memfilter ulasan profil per bintang', function () {
    $p = fotografer();
    $rizal = User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian Wibowo']);
    foreach ([5, 5, 4] as $i => $bintang) {
        $o = pesanan($p, '08:00', '09:00', 'selesai', ['code' => 'P-ULAS-'.$i]);
        \App\Models\Review::create(['order_id' => $o->id, 'customer_id' => $rizal->id, 'photographer_id' => $p->id, 'rating' => $bintang,
            'body' => 'Bagus', 'editable_until' => today()->addDays(14)]);
    }

    $this->getJson("/api/v1/photographers/{$p->slug}/reviews")->assertJsonCount(3, 'data');
    $this->getJson("/api/v1/photographers/{$p->slug}/reviews?rating=5")->assertJsonCount(2, 'data')->assertJsonPath('meta.total', 2);
    $this->getJson("/api/v1/photographers/{$p->slug}/reviews?rating=9")->assertStatus(422);
});

it('memfilter ulasan yang punya foto', function () {
    $p = fotografer();
    $rizal = User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian Wibowo']);
    foreach ([true, false] as $i => $berfoto) {
        $o = pesanan($p, '08:00', '09:00', 'selesai', ['code' => 'P-FOTO-'.$i]);
        $r = \App\Models\Review::create(['order_id' => $o->id, 'customer_id' => $rizal->id, 'photographer_id' => $p->id, 'rating' => 5,
            'body' => 'Bagus', 'editable_until' => today()->addDays(14)]);
        if ($berfoto) {
            $r->photos()->create(['path' => 'ulasan/contoh.jpg']);
        }
    }

    $this->getJson("/api/v1/photographers/{$p->slug}/reviews?with_photos=1")->assertJsonCount(1, 'data')
        ->assertJsonCount(1, 'data.0.photos')->assertJsonPath('summary.with_photos', 1);
});

it('menampilkan banner aktif sesuai kota dan jadwal di Beranda', function () {
    $jakarta = City::create(['name' => 'Jakarta Selatan', 'status' => 'aktif']);
    \App\Models\HomeBanner::create(['title' => 'Musim wisuda', 'body' => 'Pesan lebih awal.', 'image_path' => 'banner/wisuda.jpg', 'action' => 'kategori',
        'action_value' => (string) $this->wisuda->category_id, 'button_label' => 'Lihat fotografer', 'sort' => 2]);
    \App\Models\HomeBanner::create(['title' => 'Akhir pekan', 'image_path' => 'banner/akhir-pekan.jpg', 'action' => 'akhir_pekan', 'button_label' => 'Cek tanggal', 'sort' => 1]);
    \App\Models\HomeBanner::create(['title' => 'Khusus Jakarta', 'image_path' => 'banner/jakarta.jpg', 'action' => 'hasil', 'target_city_id' => $jakarta->id]);
    \App\Models\HomeBanner::create(['title' => 'Sudah lewat', 'image_path' => 'banner/lama.jpg', 'action' => 'hasil', 'ends_at' => now()->subDay()]);
    \App\Models\HomeBanner::create(['title' => 'Dimatikan', 'image_path' => 'banner/mati.jpg', 'action' => 'hasil', 'is_active' => false]);

    $this->getJson('/api/v1/home?city_id='.$this->surabaya->id)->assertJsonCount(2, 'data.banners')
        ->assertJsonPath('data.banners.0.title', 'Akhir pekan')->assertJsonPath('data.banners.1.action', 'kategori')
        ->assertJsonPath('data.banners.1.action_value', (string) $this->wisuda->category_id);
    $this->getJson('/api/v1/home?city_id='.$jakarta->id)->assertJsonCount(3, 'data.banners');
});

it('menampilkan Sesuai pencarianmu dari pencarian terakhir pengguna', function () {
    $brian = fotografer();
    $rizal = User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian Wibowo']);
    $this->getJson('/api/v1/home')->assertJsonPath('data.for_you', null);

    $this->actingAs($rizal, 'sanctum');
    $this->getJson('/api/v1/home')->assertJsonPath('data.for_you', null);
    cari();
    $this->getJson('/api/v1/home')->assertJsonPath('data.for_you.label', 'Wisuda di Surabaya')
        ->assertJsonPath('data.for_you.category_id', $this->wisuda->category_id)
        ->assertJsonPath('data.for_you.city_id', $this->surabaya->id)
        ->assertJsonPath('data.for_you.photographers.0.id', $brian->id);
});
