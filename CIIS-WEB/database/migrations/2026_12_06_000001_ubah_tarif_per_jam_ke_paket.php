<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Keputusan 6 Des 2026: harga per jam diganti paket per kategori (SCHEMA bagian 2 dan 4, RULES bagian 2).
 * Data lama diisi ulang: tiap fotografer mendapat satu paket per kategori yang dilayaninya,
 * dan pesanan lama menyimpan salinan paket dari harga yang sudah dibayar.
 */
return new class extends Migration
{
    /** Durasi minimal dan kisaran harga wajar per kategori (desain admin Kategori foto). */
    private const KATEGORI = [
        'Prewedding & Pernikahan' => [2, 500000, 5000000],
        'Wisuda' => [1, 150000, 500000],
        'Acara' => [2, 400000, 2000000],
        'Keluarga & Potret' => [1, 200000, 1000000],
        'Produk & Komersial' => [1, 250000, 1500000],
        'Liburan' => [1, 250000, 1000000],
    ];

    public function up(): void
    {
        Schema::table('categories', function (Blueprint $t) {
            $t->unsignedTinyInteger('min_duration_hours')->default(1)->after('is_active');
            $t->unsignedBigInteger('price_low')->nullable()->after('min_duration_hours');
            $t->unsignedBigInteger('price_high')->nullable()->after('price_low');
        });
        foreach (self::KATEGORI as $nama => [$jam, $bawah, $atas]) {
            DB::table('categories')->where('name', $nama)->update(['min_duration_hours' => $jam, 'price_low' => $bawah, 'price_high' => $atas]);
        }

        Schema::create('packages', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->foreignId('category_id')->constrained();
            $t->string('name', 30);
            $t->unsignedBigInteger('price');
            $t->unsignedTinyInteger('duration_hours');
            $t->unsignedSmallInteger('edit_count');
            $t->string('note', 60)->nullable();
            $t->unsignedTinyInteger('sort')->default(0);
            $t->boolean('is_active')->default(true);
            $t->string('review_status', 12)->default('wajar'); // wajar, diperiksa, minta_ubah
            $t->timestamps();
            $t->index(['category_id', 'is_active', 'price']);
            $t->index(['photographer_id', 'category_id']);
        });

        Schema::table('orders', function (Blueprint $t) {
            $t->foreignId('category_id')->nullable()->after('photographer_id')->constrained();
            $t->foreignId('package_id')->nullable()->after('photo_type_id')->constrained()->nullOnDelete();
            $t->string('package_name', 30)->nullable()->after('package_id');
            $t->string('package_note', 60)->nullable()->after('package_name');
            $t->unsignedBigInteger('package_price')->default(0)->after('portfolio_allowed');
        });
        Schema::table('photographers', function (Blueprint $t) {
            $t->timestamp('own_camera_confirmed_at')->nullable()->after('submitted_at');
        });

        $this->isiPaketDariTarifLama();

        Schema::table('orders', function (Blueprint $t) {
            $t->dropColumn(['price_per_hour', 'subtotal']);
        });
        Schema::table('orders', function (Blueprint $t) {
            $t->unsignedBigInteger('photo_type_id')->nullable()->change();
        });
        Schema::table('photographer_services', function (Blueprint $t) {
            $t->index('photo_type_id'); // pengganti indeks gabungan yang dipakai foreign key
        });
        Schema::table('photographer_services', function (Blueprint $t) {
            $t->dropIndex(['photo_type_id', 'price_per_hour']);
            $t->dropColumn('price_per_hour');
        });
        Schema::table('photographers', function (Blueprint $t) {
            $t->dropColumn(['min_hours', 'edit_per_hour']);
        });
    }

    private function isiPaketDariTarifLama(): void
    {
        $minimal = DB::table('categories')->pluck('min_duration_hours', 'id');
        foreach (DB::table('photographers')->get() as $p) {
            $perKategori = DB::table('photographer_services as s')->join('photo_types as j', 'j.id', '=', 's.photo_type_id')
                ->where('s.photographer_id', $p->id)->where('s.price_per_hour', '>', 0)
                ->groupBy('j.category_id')->selectRaw('j.category_id, min(s.price_per_hour) as harga')->get();
            foreach ($perKategori as $k) {
                $jam = max((int) $p->min_hours, (int) ($minimal[$k->category_id] ?? 1), 1);
                DB::table('packages')->insert([
                    'photographer_id' => $p->id, 'category_id' => $k->category_id, 'name' => 'Paket Dasar',
                    'price' => (int) $k->harga * $jam, 'duration_hours' => $jam,
                    'edit_count' => max(15, (int) $p->edit_per_hour) * $jam,
                    'created_at' => now(), 'updated_at' => now(),
                ]);
            }
        }
        foreach (DB::table('orders')->get() as $o) {
            DB::table('orders')->where('id', $o->id)->update([
                'category_id' => DB::table('photo_types')->where('id', $o->photo_type_id)->value('category_id'),
                'package_name' => 'Paket Dasar', 'package_price' => $o->subtotal,
            ]);
        }
    }

    public function down(): void
    {
        // Sengaja tidak dibalik: harga per jam sudah tidak dipakai. Pulihkan dari cadangan database kalau perlu.
    }
};
