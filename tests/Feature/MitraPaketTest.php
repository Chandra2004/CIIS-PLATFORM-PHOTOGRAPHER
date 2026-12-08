<?php

use App\Models\Category;
use App\Models\City;
use App\Models\District;
use App\Models\Order;
use App\Models\Photographer;
use App\Models\PhotoType;
use App\Models\User;
use Database\Seeders\KatalogSeeder;

beforeEach(function () {
    $this->seed(KatalogSeeder::class);
    $this->prewed = Category::where('name', 'Prewedding & Pernikahan')->first();
    $surabaya = City::where('name', 'Surabaya')->first();
    $kec = District::where('name', 'Wonokromo')->first();
    $this->user = User::create(['phone' => '+6281234567891', 'name' => 'Brian Yudha Alfid Prawira']);
    $this->p = Photographer::create(['user_id' => $this->user->id, 'display_name' => 'Brian Yudha Alfid Prawira', 'slug' => 'brianyudha',
        'application_status' => 'disetujui', 'home_city_id' => $surabaya->id, 'district_id' => $kec->id]);
    $this->p->cities()->attach($surabaya);
    $this->p->services()->create(['photo_type_id' => PhotoType::where('name', 'Prewedding')->value('id')]);
    $this->actingAs($this->user, 'sanctum');
});

function paket(array $ubah = []): array
{
    return $ubah + ['category_id' => test()->prewed->id, 'name' => 'Prewedding Dasar', 'price' => 600000, 'duration_hours' => 3, 'edit_count' => 45, 'note' => '1 lokasi'];
}

it('menambah paket dan menampilkannya per kategori', function () {
    $this->postJson('/api/v1/mitra/packages', paket())->assertCreated()
        ->assertJsonPath('data.name', 'Prewedding Dasar')->assertJsonPath('data.review_status', 'wajar');

    $this->getJson('/api/v1/mitra/packages')->assertOk()
        ->assertJsonPath('data.0.category', 'Prewedding & Pernikahan')->assertJsonPath('data.0.min_duration_hours', 2)
        ->assertJsonPath('data.0.packages.0.edit_count', 45);
});

it('menolak durasi di bawah minimal kategori dan foto edit kurang dari 15 per jam', function () {
    $this->postJson('/api/v1/mitra/packages', paket(['duration_hours' => 1, 'edit_count' => 15]))
        ->assertStatus(422)->assertJsonPath('error.code', 'durasi_kurang')->assertJsonPath('error.message', 'Prewedding & Pernikahan minimal 2 jam.');
    $this->postJson('/api/v1/mitra/packages', paket(['edit_count' => 40]))
        ->assertStatus(422)->assertJsonPath('error.code', 'foto_edit_kurang')->assertJsonPath('error.message', 'Minimal 45 foto untuk 3 jam.');
    $this->postJson('/api/v1/mitra/packages', paket(['name' => str_repeat('a', 31)]))->assertStatus(422);
    $this->postJson('/api/v1/mitra/packages', paket(['duration_hours' => 9, 'edit_count' => 135]))->assertStatus(422);
});

it('menolak kategori yang tidak dilayani', function () {
    $this->postJson('/api/v1/mitra/packages', paket(['category_id' => Category::where('name', 'Wisuda')->value('id'), 'duration_hours' => 1, 'edit_count' => 15]))
        ->assertStatus(422)->assertJsonPath('error.code', 'kategori_tidak_dilayani');
});

it('membatasi 3 paket aktif per kategori', function () {
    foreach (range(1, 3) as $i) {
        $this->postJson('/api/v1/mitra/packages', paket(['name' => "Paket {$i}"]))->assertCreated();
    }
    $this->postJson('/api/v1/mitra/packages', paket(['name' => 'Paket 4']))->assertStatus(422)->assertJsonPath('error.code', 'batas_paket');
    $id = $this->p->packages()->value('id');
    $this->putJson("/api/v1/mitra/packages/{$id}", ['is_active' => false])->assertOk()->assertJsonPath('data.is_active', false);
    $this->postJson('/api/v1/mitra/packages', paket(['name' => 'Paket 4']))->assertCreated();
    $this->putJson("/api/v1/mitra/packages/{$id}", ['is_active' => true])->assertStatus(422)->assertJsonPath('error.code', 'batas_paket');
});

it('menandai harga di luar kisaran wajar untuk diperiksa admin tapi tetap menyimpannya', function () {
    $this->postJson('/api/v1/mitra/packages', paket(['price' => 300000]))->assertCreated()->assertJsonPath('data.review_status', 'diperiksa');
    $this->getJson("/api/v1/mitra/packages/price-guide?category_id={$this->prewed->id}")->assertOk()
        ->assertJsonPath('data.price_low', 500000)->assertJsonPath('data.price_high', 5000000)->assertJsonPath('data.city', 'Surabaya');
});

it('hanya menonaktifkan paket yang pernah dipesan', function () {
    $id = $this->postJson('/api/v1/mitra/packages', paket())->json('data.id');
    $kosong = $this->postJson('/api/v1/mitra/packages', paket(['name' => 'Prewedding Lengkap', 'price' => 1200000, 'duration_hours' => 5, 'edit_count' => 80]))->json('data.id');
    Order::create(['code' => 'P-TEST-1', 'customer_id' => User::create(['phone' => '+6281234567890', 'name' => 'Rizal'])->id, 'photographer_id' => $this->p->id,
        'category_id' => $this->prewed->id, 'package_id' => $id, 'package_name' => 'Prewedding Dasar', 'package_price' => 600000,
        'event_date' => today()->addWeek(), 'start_time' => '08:00', 'end_time' => '11:00', 'duration_hours' => 3,
        'location_text' => 'Surabaya', 'lat' => -7.25, 'lng' => 112.75, 'total' => 600000, 'edit_quota' => 45, 'status' => 'terjadwal']);

    $this->deleteJson("/api/v1/mitra/packages/{$id}")->assertStatus(409)->assertJsonPath('error.code', 'paket_pernah_dipesan');
    $this->deleteJson("/api/v1/mitra/packages/{$kosong}")->assertOk();
});

it('menolak paket dari akun yang belum disetujui', function () {
    $this->p->update(['application_status' => 'menunggu']);
    $this->postJson('/api/v1/mitra/packages', paket())->assertStatus(403)->assertJsonPath('error.code', 'bukan_mitra_aktif');
});
