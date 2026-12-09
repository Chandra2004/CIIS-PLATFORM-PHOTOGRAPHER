<?php

use App\Mail\PengingatBayar;
use App\Models\BankAccount;
use App\Models\City;
use App\Models\District;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Photographer;
use App\Models\PhotoType;
use App\Models\Refund;
use App\Models\User;
use App\Models\Voucher;
use App\Services\Bayar\GerbangBayarMidtrans;
use App\Services\Bayar\GerbangBayarPalsu;
use App\Services\LayananPesanan;
use Carbon\CarbonInterface;
use Database\Seeders\KatalogSeeder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Illuminate\Testing\TestResponse;

beforeEach(function () {
    config(['ciis.pembayaran.driver' => 'palsu']);
    $this->seed(KatalogSeeder::class);
    $this->wisuda = PhotoType::where('name', 'Wisuda')->first();
    $this->tanggal = today()->addDay()->next(CarbonInterface::SATURDAY)->toDateString();
    $this->rizal = User::create(['phone' => '+6281234567890', 'name' => 'Rizal Oktavian Wibowo', 'email' => 'rizal@contoh.test']);
    $this->brian = fotograferPesan('instan');
    $this->actingAs($this->rizal, 'sanctum');
});

/** Fotografer Wisuda dengan paket 1, 2, dan 3 jam (Rp150.000 per jam, 15 foto per jam), jam kerja Sabtu 08.00 sampai 14.00, jeda 1 jam. */
function fotograferPesan(string $mode, string $nama = 'Brian Yudha Alfid Prawira'): Photographer
{
    static $n = 0;
    $n++;
    $kec = District::where('name', 'Wonokromo')->first();
    $user = User::create(['phone' => '+6281200000'.str_pad((string) $n, 3, '0', STR_PAD_LEFT), 'name' => $nama]);
    $p = $user->photographer()->create([
        'display_name' => $nama, 'slug' => 'pesan'.$n, 'application_status' => 'disetujui', 'is_online' => true, 'booking_mode' => $mode,
        'district_id' => $kec->id, 'base_lat' => $kec->lat, 'base_lng' => $kec->lng, 'buffer_minutes' => 60,
    ]);
    $p->cities()->attach(City::where('name', 'Surabaya')->first());
    $p->services()->create(['photo_type_id' => test()->wisuda->id]);
    foreach ([1, 2, 3] as $jam) {
        $p->packages()->create(['category_id' => test()->wisuda->category_id, 'name' => "Wisuda {$jam} Jam", 'price' => 150000 * $jam, 'duration_hours' => $jam, 'edit_count' => 15 * $jam]);
    }
    BankAccount::create(['photographer_id' => $p->id, 'bank_code' => 'BCA', 'account_number' => '1234564821', 'account_last4' => '4821',
        'holder_name' => $nama, 'name_matches_ktp' => true, 'verified_at' => now()]);
    $p->availabilityRules()->create(['weekday' => 6, 'start_time' => '08:00', 'end_time' => '14:00']);

    return $p;
}

/** Id paket fotografer dengan durasi ini. */
function paketJam(Photographer $p, int $jam): int
{
    return $p->packages()->where('duration_hours', $jam)->value('id');
}

/** Isian pesan; 'duration' memilih paket dengan durasi itu (bawaan paket 2 jam Rp300.000). */
function isianPesan(array $ubah = []): array
{
    $p = Photographer::find($ubah['photographer_id'] ?? test()->brian->id);
    $jam = $ubah['duration'] ?? 2;
    unset($ubah['duration']);

    return $ubah + [
        'photographer_id' => $p->id, 'package_id' => paketJam($p, $jam), 'date' => test()->tanggal,
        'start_time' => '09:00', 'location_text' => 'Kampus ITATS, Sukolilo', 'note' => 'Wisuda pagi',
    ];
}

/** Kirim notifikasi seperti Midtrans, dengan tanda tangan simulasi. */
function notifikasi(string $id, string $status, int $nominal, string $kode = '200'): TestResponse
{
    $n = ['order_id' => $id, 'status_code' => $kode, 'gross_amount' => number_format($nominal, 2, '.', ''), 'transaction_status' => $status, 'payment_type' => 'qris'];
    $n['signature_key'] = GerbangBayarPalsu::tandaTangan($n);

    return test()->postJson('/api/v1/webhooks/midtrans', $n);
}

it('menghitung harga paket, jatah foto edit dari paket, dan potongan voucher', function () {
    Voucher::create(['photographer_id' => $this->brian->id, 'code' => 'WISUDAITATS', 'type' => 'rupiah', 'value' => 50000, 'min_order' => 300000, 'quota' => 5, 'valid_until' => now()->addMonth()]);

    $this->postJson('/api/v1/orders/quote', isianPesan(['duration' => 3, 'voucher_code' => 'wisudaitats']))->assertOk()
        ->assertJsonPath('data.package_price', 450000)->assertJsonPath('data.package.name', 'Wisuda 3 Jam')->assertJsonPath('data.discount', 50000)->assertJsonPath('data.total', 400000)
        ->assertJsonPath('data.edit_quota', 45)->assertJsonPath('data.end_time', '12:00')->assertJsonPath('data.service_fee', 0);
    $this->postJson('/api/v1/orders/quote', isianPesan(['duration' => 1, 'voucher_code' => 'WISUDAITATS']))
        ->assertStatus(409)->assertJsonPath('error.code', 'voucher_tidak_berlaku')->assertJsonPath('error.reason', 'minimal');
    $this->getJson("/api/v1/vouchers/available?photographer_id={$this->brian->id}&package_id=".paketJam($this->brian, 1))
        ->assertJsonPath('data.0.usable', false)->assertJsonPath('data.0.code', 'WISUDAITATS');
});

it('membuat pesanan yang menahan jam 15 menit dan menyembunyikan jam itu dari pelanggan lain', function () {
    $r = $this->postJson('/api/v1/orders', isianPesan())->assertCreated()
        ->assertJsonPath('data.order.status', 'menunggu_pembayaran')->assertJsonPath('data.order.total', 300000);
    // Pelanggan baru tanpa pilihan metode: QRIS (RULES 48).
    expect($r->json('data.payment.method'))->toBe('qris')->and($r->json('data.payment.instructions.simulasi_url'))->toContain('/bayar-palsu/');
    expect(Order::first()->hold_expires_at->between(now()->addMinutes(14), now()->addMinutes(16)))->toBeTrue();

    // 09.00 sampai 11.00 ditahan, jeda 1 jam: 08.00 sampai 11.00 tertutup untuk sesi 1 jam.
    $this->getJson("/api/v1/photographers/{$this->brian->slug}/slots?date={$this->tanggal}&package_id=".paketJam($this->brian, 1))->assertJsonPath('data', ['12:00', '13:00']);

    $oktavian = User::create(['phone' => '+6281234567893', 'name' => 'Oktavian Wibowo']);
    $this->actingAs($oktavian, 'sanctum')->postJson('/api/v1/orders', isianPesan())->assertStatus(409)->assertJsonPath('error.code', 'jam_sudah_dipesan');
});

it('membatasi 2 pesanan yang menunggu bayar per akun', function () {
    $this->postJson('/api/v1/orders', isianPesan(['start_time' => '08:00', 'duration' => 1]))->assertCreated();
    $this->postJson('/api/v1/orders', isianPesan(['start_time' => '13:00', 'duration' => 1]))->assertCreated();
    $chandra = fotograferPesan('manual', 'Chandra Tri Antomo');

    $this->postJson('/api/v1/orders', isianPesan(['photographer_id' => $chandra->id]))
        ->assertStatus(409)->assertJsonPath('error.code', 'batas_menunggu_bayar')->assertJsonCount(2, 'error.orders');
});

it('menjadwalkan pesanan instant booking setelah notifikasi bayar yang sah, sekali saja', function () {
    $kode = $this->postJson('/api/v1/orders', isianPesan())->json('data.order.code');

    notifikasi("{$kode}-1", 'settlement', 999)->assertOk(); // nominal beda: diabaikan
    expect(Order::first()->status->value)->toBe('menunggu_pembayaran');

    $palsu = ['order_id' => "{$kode}-1", 'status_code' => '200', 'gross_amount' => '300000.00', 'transaction_status' => 'settlement', 'signature_key' => 'salah'];
    $this->postJson('/api/v1/webhooks/midtrans', $palsu)->assertStatus(403);

    notifikasi("{$kode}-1", 'settlement', 300000)->assertOk();
    notifikasi("{$kode}-1", 'settlement', 300000)->assertOk(); // notifikasi ganda
    $o = Order::first();
    expect($o->status->value)->toBe('terjadwal')->and($o->confirmed_at)->not->toBeNull()
        ->and($o->events()->where('status', 'terjadwal')->count())->toBe(1);
    $this->getJson("/api/v1/orders/{$kode}/payment-status")->assertJsonPath('data.status', 'terjadwal')->assertJsonPath('data.payment.status', 'settlement');
});

it('menahan jam saat pembayaran ditolak, lalu kedaluwarsa dan melepas jam serta voucher', function () {
    $v = Voucher::create(['photographer_id' => $this->brian->id, 'code' => 'HEMAT', 'type' => 'persen', 'value' => 10, 'quota' => 5, 'valid_until' => now()->addMonth()]);
    $kode = $this->postJson('/api/v1/orders', isianPesan(['voucher_code' => 'HEMAT']))->json('data.order.code');
    expect($v->fresh()->used_count)->toBe(1);

    notifikasi("{$kode}-1", 'deny', 270000, '202');
    expect(Order::first()->status->value)->toBe('menunggu_pembayaran');

    $this->travel(16)->minutes();
    $this->artisan('ciis:bersihkan-pesanan')->assertSuccessful();
    expect(Order::first()->status->value)->toBe('kedaluwarsa')->and($v->fresh()->used_count)->toBe(0);
    $this->getJson("/api/v1/photographers/{$this->brian->slug}/slots?date={$this->tanggal}&package_id=".paketJam($this->brian, 1))->assertJsonCount(6, 'data');
});

it('mengembalikan uang yang dibayar setelah kedaluwarsa', function () {
    $kode = $this->postJson('/api/v1/orders', isianPesan())->json('data.order.code');
    $this->travel(16)->minutes();
    $this->artisan('ciis:bersihkan-pesanan');

    notifikasi("{$kode}-1", 'settlement', 300000)->assertOk();
    expect(Order::first()->status->value)->toBe('kedaluwarsa')
        ->and(Refund::where('reason', 'bayar_setelah_kedaluwarsa')->value('amount'))->toBe(300000);
});

it('menjeda pemesanan 24 jam setelah 3 pesanan kedaluwarsa dalam sehari', function () {
    foreach (['08:00', '10:00', '12:00'] as $jam) {
        $this->postJson('/api/v1/orders', isianPesan(['start_time' => $jam, 'duration' => 1]))->assertCreated();
        $this->travel(16)->minutes();
        $this->artisan('ciis:bersihkan-pesanan');
    }

    $this->postJson('/api/v1/orders', isianPesan(['start_time' => '13:00', 'duration' => 1]))->assertStatus(429)->assertJsonPath('error.code', 'pemesanan_dijeda');
});

it('meminta konfirmasi fotografer manual, yang bisa menyetujui atau menolak dengan refund penuh', function () {
    $chandra = fotograferPesan('manual', 'Chandra Tri Antomo');
    $kode = $this->postJson('/api/v1/orders', isianPesan(['photographer_id' => $chandra->id]))->json('data.order.code');
    notifikasi("{$kode}-1", 'settlement', 300000);
    expect(Order::first()->status->value)->toBe('menunggu_konfirmasi');

    $this->actingAs($chandra->user, 'sanctum');
    $this->getJson('/api/v1/mitra/home')->assertJsonCount(1, 'data.awaiting')->assertJsonPath('data.awaiting.0.earnings', 285000)
        ->assertJsonPath('data.awaiting.0.customer.name', 'Rizal Oktavian Wibowo');
    $this->postJson("/api/v1/mitra/orders/{$kode}/reject", ['reason' => 'Jadwal bentrok'])->assertOk()->assertJsonPath('data.status', 'dibatalkan');
    expect(Refund::where('reason', 'ditolak_fotografer')->value('amount'))->toBe(300000);
    $this->postJson("/api/v1/mitra/orders/{$kode}/confirm")->assertStatus(409);
});

it('membatalkan otomatis konfirmasi manual yang tidak dijawab 2 jam', function () {
    $chandra = fotograferPesan('manual', 'Chandra Tri Antomo');
    $kode = $this->postJson('/api/v1/orders', isianPesan(['photographer_id' => $chandra->id]))->json('data.order.code');
    notifikasi("{$kode}-1", 'settlement', 300000);

    $this->travel(121)->minutes();
    $this->artisan('ciis:bersihkan-pesanan');
    expect(Order::first()->status->value)->toBe('dibatalkan')->and(Refund::where('reason', 'tidak_dikonfirmasi')->exists())->toBeTrue();
    $this->actingAs($chandra->user, 'sanctum')->postJson("/api/v1/mitra/orders/{$kode}/confirm")->assertStatus(409);
});

it('menyalakan sakelar Online dan menyembunyikan pesanan yang belum dibayar dari fotografer', function () {
    $kode = $this->postJson('/api/v1/orders', isianPesan())->json('data.order.code');
    $this->actingAs($this->brian->user, 'sanctum');

    $this->putJson('/api/v1/mitra/status', ['is_online' => false])->assertJsonPath('data.is_online', false);
    expect($this->brian->fresh()->is_online)->toBeFalse();
    $this->getJson("/api/v1/mitra/orders/{$kode}")->assertStatus(404);
    $this->actingAs($this->rizal, 'sanctum')->getJson('/api/v1/mitra/home')->assertStatus(403);
});

it('menjalankan halaman simulasi bayar sampai pesanan terjadwal', function () {
    $kode = $this->postJson('/api/v1/orders', isianPesan(['payment_method' => 'gopay']))->json('data.order.code');

    $this->get("/bayar-palsu/{$kode}-1")->assertOk();
    $this->post("/bayar-palsu/{$kode}-1", ['hasil' => 'berhasil', 'metode' => 'gopay'])->assertRedirect();
    expect(Order::first()->status->value)->toBe('terjadwal')->and(Payment::first()->method)->toBe('gopay');

    config(['ciis.pembayaran.driver' => 'midtrans']);
    $this->get("/bayar-palsu/{$kode}-1")->assertNotFound();
});

it('memakai Midtrans Core API sandbox saja dan mengecek tanda tangan dengan kunci server', function () {
    expect(fn () => new GerbangBayarMidtrans('Mid-server-produksi'))->toThrow(RuntimeException::class, 'sandbox');

    config(['ciis.pembayaran.driver' => 'midtrans', 'ciis.pembayaran.midtrans_server_key' => 'SB-Mid-server-uji']);
    Http::fake([
        'api.sandbox.midtrans.com/v2/charge' => Http::sequence()
            ->push(['status_code' => '201', 'transaction_id' => 'trx-1', 'va_numbers' => [['bank' => 'bca', 'va_number' => '12345678901']]])
            ->push(['status_code' => '201', 'transaction_id' => 'trx-2', 'actions' => [['name' => 'generate-qr-code', 'url' => 'https://api.sandbox.midtrans.com/v2/qris/trx-2/qr-code']]]),
        'api.sandbox.midtrans.com/v2/*/cancel' => Http::response(['status_code' => '200']),
        'api.sandbox.midtrans.com/v2/*/status' => Http::response(['status_code' => '201', 'transaction_status' => 'pending', 'gross_amount' => '300000.00']),
    ]);

    $r = $this->postJson('/api/v1/orders', isianPesan(['payment_method' => 'bca']))->assertCreated()
        ->assertJsonPath('data.payment.instructions.va_number', '12345678901')->assertJsonPath('data.payment.instructions.bank', 'bca');
    $kode = $r->json('data.order.code');
    Http::assertSent(fn ($q) => str_ends_with($q->url(), '/v2/charge') && $q['payment_type'] === 'bank_transfer' && $q['bank_transfer']['bank'] === 'bca'
        && $q['transaction_details'] === ['order_id' => "{$kode}-1", 'gross_amount' => 300000] && $q['custom_expiry']['expiry_duration'] === 15);

    // Ganti ke QRIS: tagihan baru -2, tagihan lama dibatalkan di Midtrans.
    $this->postJson("/api/v1/orders/{$kode}/payment", ['payment_method' => 'qris'])->assertOk()
        ->assertJsonPath('data.payment.method', 'qris')->assertJsonPath('data.payment.instructions.qr_url', 'https://api.sandbox.midtrans.com/v2/qris/trx-2/qr-code');
    Http::assertSent(fn ($q) => str_ends_with($q->url(), "/v2/{$kode}-1/cancel"));
    expect(Payment::where('midtrans_order_id', "{$kode}-1")->value('status'))->toBe('deny');

    // Notifikasi dengan tanda tangan simulasi ditolak saat memakai Midtrans.
    notifikasi("{$kode}-2", 'settlement', 300000)->assertStatus(403);
    $n = ['order_id' => "{$kode}-2", 'status_code' => '200', 'gross_amount' => '300000.00', 'transaction_status' => 'settlement', 'payment_type' => 'qris'];
    $n['signature_key'] = hash('sha512', $n['order_id'].$n['status_code'].$n['gross_amount'].'SB-Mid-server-uji');
    $this->postJson('/api/v1/webhooks/midtrans', $n)->assertOk();
    expect(Order::first()->status->value)->toBe('terjadwal')->and($this->rizal->fresh()->last_payment_method)->toBe('qris');
});

it('tetap melunasi pesanan kalau tagihan lama gagal dibatalkan lalu dibayar', function () {
    config(['ciis.pembayaran.driver' => 'midtrans', 'ciis.pembayaran.midtrans_server_key' => 'SB-Mid-server-uji']);
    $vaDibayar = false;
    Http::fake([
        'api.sandbox.midtrans.com/v2/charge' => Http::sequence()
            ->push(['status_code' => '201', 'transaction_id' => 'trx-1', 'va_numbers' => [['bank' => 'bca', 'va_number' => '12345678901']]])
            ->push(['status_code' => '201', 'transaction_id' => 'trx-2', 'actions' => [['name' => 'generate-qr-code', 'url' => 'https://contoh/qr']]]),
        'api.sandbox.midtrans.com/v2/*/cancel' => Http::response(['status_code' => '500'], 500),
        // Tagihan -1 (VA lama) dibayar setelah pelanggan pindah ke QRIS; tagihan -2 tetap menunggu.
        'api.sandbox.midtrans.com/v2/*/status' => function ($q) use (&$vaDibayar) {
            $id = explode('/', $q->url())[4];

            return Http::response(['order_id' => $id, 'status_code' => '200', 'gross_amount' => '300000.00', 'payment_type' => 'bank_transfer',
                'transaction_status' => $vaDibayar && str_ends_with($id, '-1') ? 'settlement' : 'pending']);
        },
    ]);

    $kode = $this->postJson('/api/v1/orders', isianPesan(['payment_method' => 'bca']))->json('data.order.code');
    $this->postJson("/api/v1/orders/{$kode}/payment", ['payment_method' => 'qris'])->assertOk();
    expect(Payment::where('midtrans_order_id', "{$kode}-1")->value('status'))->toBe('pending');

    $vaDibayar = true;
    $this->getJson("/api/v1/orders/{$kode}/payment-status")->assertOk();
    expect(Order::first()->status->value)->toBe('terjadwal');
});

it('mengganti metode bayar dengan tagihan baru dan menolak metode yang belum tersedia', function () {
    $this->postJson('/api/v1/orders', isianPesan(['payment_method' => 'ovo']))->assertStatus(422)->assertJsonPath('error.code', 'metode_tidak_tersedia');
    expect(Order::count())->toBe(0);

    $kode = $this->postJson('/api/v1/orders', isianPesan())->json('data.order.code');
    // Metode sama: tagihan yang ada dipakai lagi.
    $this->postJson("/api/v1/orders/{$kode}/payment", ['payment_method' => 'qris'])->assertOk();
    expect(Payment::count())->toBe(1);

    $this->postJson("/api/v1/orders/{$kode}/payment", ['payment_method' => 'mandiri'])->assertOk()
        ->assertJsonPath('data.payment.instructions.biller_code', '70012')->assertJsonPath('data.order.payment.method', 'mandiri');
    expect(Payment::where('midtrans_order_id', "{$kode}-2")->exists())->toBeTrue();

    notifikasi("{$kode}-2", 'settlement', 300000);
    $this->postJson("/api/v1/orders/{$kode}/payment", ['payment_method' => 'bni'])->assertStatus(409)->assertJsonPath('error.code', 'status_berubah');
    expect($this->rizal->fresh()->last_payment_method)->toBe('mandiri');
});

it('menyalin paket ke pesanan sehingga ubah paket tidak mengubah pesanan yang sudah dibuat', function () {
    $kode = $this->postJson('/api/v1/orders', isianPesan())->assertCreated()
        ->assertJsonPath('data.order.package.name', 'Wisuda 2 Jam')->assertJsonPath('data.order.edit_quota', 30)->json('data.order.code');
    $this->brian->packages()->where('duration_hours', 2)->update(['name' => 'Wisuda Baru', 'price' => 999000]);

    $this->getJson("/api/v1/orders/{$kode}")->assertJsonPath('data.package.name', 'Wisuda 2 Jam')
        ->assertJsonPath('data.package.price', 300000)->assertJsonPath('data.total', 300000);
});

it('menolak pesanan dengan paket yang sudah nonaktif', function () {
    $this->brian->packages()->where('duration_hours', 2)->update(['is_active' => false]);

    $this->postJson('/api/v1/orders/quote', isianPesan())->assertStatus(409)->assertJsonPath('error.code', 'paket_berubah');
});

it('tidak bisa Online sebelum ada paket aktif dan rekening terverifikasi', function () {
    $this->actingAs($this->brian->user, 'sanctum');
    $this->brian->bankAccount()->delete();
    $this->brian->packages()->update(['is_active' => false]);

    $this->putJson('/api/v1/mitra/status', ['is_online' => true])->assertStatus(422)
        ->assertJsonPath('error.code', 'data_belum_lengkap')->assertJsonPath('error.missing', ['Paket', 'Rekening']);
    $this->putJson('/api/v1/mitra/status', ['is_online' => false])->assertOk();
});

it('memotong komisi 5% dari harga paket setelah voucher, maksimal Rp100.000, dan 0% untuk Pro', function () {
    $kode = $this->postJson('/api/v1/orders', isianPesan())->json('data.order.code');
    $o = Order::where('code', $kode)->first();
    expect($o->commission_rate)->toBe(5)->and($o->commission_amount)->toBe(15000)->and($o->photographer_net)->toBe(285000);

    $o->update(['package_price' => 3000000, 'total' => 3000000]);
    expect(app(LayananPesanan::class)->komisi($this->brian, 3000000))->toBe(['rate' => 5, 'amount' => 100000]);

    $this->brian->update(['pro_until' => now()->addMonth()]);
    expect(app(LayananPesanan::class)->komisi($this->brian->fresh(), 300000))->toBe(['rate' => 0, 'amount' => 0]);
});

it('menulis aturan batal satu baris dan memilih metode bayar terakhir di ringkasan', function () {
    $tanggal = Carbon::parse($this->tanggal);
    $r = $this->postJson('/api/v1/orders/quote', isianPesan())->assertOk()->assertJsonPath('data.last_payment_method', null);
    $batas = $tanggal->copy()->subDays(7);
    expect($r->json('data.cancel_rule'))->toBe($batas->isAfter(today())
        ? 'Batal sampai '.$batas->day.' '.$batas->translatedFormat('M').', uang kembali penuh.'
        : 'Batal 2 sampai 6 hari sebelum sesi, uang kembali 50%.');

    $kode = $this->postJson('/api/v1/orders', isianPesan())->json('data.order.code');
    notifikasi("{$kode}-1", 'settlement', 300000);
    expect($this->rizal->fresh()->last_payment_method)->toBe('qris');
    $this->actingAs($this->rizal->fresh(), 'sanctum')
        ->postJson('/api/v1/orders/quote', isianPesan(['start_time' => '12:00', 'duration' => 1]))->assertJsonPath('data.last_payment_method', 'qris');
});

it('mengirim email Selesaikan pembayaranmu sekali, 5 menit sebelum batas bayar', function () {
    Mail::fake();
    $this->postJson('/api/v1/orders', isianPesan())->assertCreated();

    $this->travel(9)->minutes();
    $this->artisan('ciis:bersihkan-pesanan');
    Mail::assertNothingSent();

    $this->travel(2)->minutes();
    $this->artisan('ciis:bersihkan-pesanan');
    $this->artisan('ciis:bersihkan-pesanan');
    Mail::assertSent(PengingatBayar::class, 1);
});

it('menyimpan pesan otomatis saat Offline tanpa menghapus isinya saat dimatikan', function () {
    $this->actingAs($this->brian->user, 'sanctum');
    $this->getJson('/api/v1/mitra/home')->assertJsonPath('data.auto_reply_offline_on', true)
        ->assertJsonPath('data.auto_reply_offline', 'Halo, terima kasih sudah menghubungi. Saya sedang tidak aktif dan akan membalas paling lambat besok pagi.');

    $this->putJson('/api/v1/mitra/status', ['is_online' => false, 'auto_reply_offline' => 'Saya balas besok pagi ya.'])
        ->assertOk()->assertJsonPath('data.auto_reply_offline', 'Saya balas besok pagi ya.');
    $this->putJson('/api/v1/mitra/status', ['is_online' => false, 'auto_reply_offline_on' => false])
        ->assertJsonPath('data.auto_reply_offline_on', false)->assertJsonPath('data.auto_reply_offline', 'Saya balas besok pagi ya.');

    $this->putJson('/api/v1/mitra/status', ['is_online' => false, 'auto_reply_offline' => str_repeat('a', 301)])->assertStatus(422);
});

it('menolak lokasi acara di luar kota layanan fotografer dan memberi tahu kota yang dilayani', function () {
    // Taman Bungkul (Wonokromo, Surabaya) terjangkau; Malang (sekitar 80 km) tidak.
    $this->getJson("/api/v1/photographers/{$this->brian->slug}/reach?lat=-7.2913&lng=112.7398")->assertOk()
        ->assertJsonPath('data.reachable', true)->assertJsonPath('data.cities', ['Surabaya']);
    $this->getJson("/api/v1/photographers/{$this->brian->slug}/reach?lat=-7.9666&lng=112.6326")->assertOk()
        ->assertJsonPath('data.reachable', false)->assertJsonPath('data.cities', ['Surabaya']);

    $this->postJson('/api/v1/orders', isianPesan(['lat' => -7.9666, 'lng' => 112.6326]))
        ->assertStatus(409)->assertJsonPath('error.code', 'lokasi_belum_terjangkau')->assertJsonPath('error.cities', ['Surabaya']);
    $this->postJson('/api/v1/orders', isianPesan(['lat' => -7.2913, 'lng' => 112.7398]))->assertCreated();
    expect((float) Order::first()->lat)->toBe(-7.2913);
});

it('menampilkan titik fotografer di kartu hasil dengan koordinat yang dibulatkan', function () {
    $kartu = $this->getJson("/api/v1/photographers?city_id={$this->brian->cities()->value('cities.id')}")->assertOk()->json('data.0');
    expect($kartu['lat'])->toBe(-7.29)->and($kartu['lng'])->toBe(112.74);
});
