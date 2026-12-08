<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// SCHEMA bagian 2: fotografer (Mitra).
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('photographers', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->unique()->constrained();
            $t->string('display_name', 100);
            $t->string('slug', 60)->unique();
            $t->text('bio')->nullable();
            $t->unsignedTinyInteger('experience_years')->default(0);
            $t->string('style', 100)->nullable();
            $t->foreignId('district_id')->nullable()->constrained();
            $t->decimal('base_lat', 10, 7)->nullable();
            $t->decimal('base_lng', 10, 7)->nullable();
            $t->string('application_status', 20)->default('draf'); // draf, menunggu, perlu_perbaikan, disetujui, daftar_tunggu, verifikasi_ulang
            $t->boolean('is_online')->default(false);
            $t->string('booking_mode', 10)->default('instan'); // instan, manual
            $t->unsignedSmallInteger('buffer_minutes')->default(60);
            $t->unsignedTinyInteger('min_hours')->default(1);
            $t->unsignedTinyInteger('edit_per_hour')->default(15);
            $t->string('watermark_type', 10)->default('teks'); // teks, logo
            $t->string('watermark_text', 60)->nullable();
            $t->string('watermark_logo_path')->nullable();
            $t->decimal('rating_avg', 3, 2)->default(0);
            $t->unsignedInteger('rating_count')->default(0);
            $t->unsignedInteger('sessions_done')->default(0);
            $t->boolean('is_experienced')->default(false);
            $t->timestamp('pro_until')->nullable();
            $t->timestamp('frozen_until')->nullable();
            $t->timestamps();
            $t->index(['application_status', 'is_online']);
        });
        Schema::create('photographer_identities', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->unique()->constrained()->cascadeOnDelete();
            $t->text('nik'); // terenkripsi
            $t->string('ktp_name', 100);
            $t->string('ktp_photo_path');
            $t->string('selfie_path');
            $t->timestamp('liveness_passed_at')->nullable();
            $t->foreignId('reviewed_by_admin_id')->nullable()->constrained('admins')->nullOnDelete();
            $t->text('review_note')->nullable();
            $t->timestamps();
        });
        Schema::create('bank_accounts', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->string('bank_code', 20);
            $t->text('account_number'); // terenkripsi
            $t->string('account_last4', 4);
            $t->string('holder_name', 100);
            $t->boolean('name_matches_ktp')->default(false);
            $t->timestamp('verified_at')->nullable();
            $t->timestamps();
        });
        Schema::create('photographer_services', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->foreignId('photo_type_id')->constrained();
            $t->unsignedBigInteger('price_per_hour');
            $t->timestamps();
            $t->unique(['photographer_id', 'photo_type_id']);
            $t->index(['photo_type_id', 'price_per_hour']);
        });
        Schema::create('photographer_cities', function (Blueprint $t) {
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->foreignId('city_id')->constrained()->index();
            $t->primary(['photographer_id', 'city_id']);
        });
        Schema::create('equipment', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->string('type', 20); // kamera, lensa, flash, cadangan
            $t->string('brand_model', 100);
            $t->unsignedTinyInteger('megapixel')->nullable();
            $t->string('photo_path')->nullable();
            $t->string('serial_photo_path')->nullable();
            $t->string('status', 20)->default('menunggu'); // menunggu, disetujui, ditolak
            $t->timestamps();
        });
        Schema::create('albums', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->foreignId('category_id')->nullable()->constrained()->nullOnDelete();
            $t->string('title', 100);
            $t->string('location', 100)->nullable();
            $t->date('taken_month')->nullable();
            $t->unsignedBigInteger('cover_photo_id')->nullable(); // album_photos.id, diisi setelah foto ada
            $t->unsignedSmallInteger('sort')->default(0);
            $t->timestamps();
        });
        Schema::create('album_photos', function (Blueprint $t) {
            $t->id();
            $t->foreignId('album_id')->constrained()->cascadeOnDelete();
            $t->string('path');
            $t->string('thumb_path')->nullable();
            $t->unsignedSmallInteger('sort')->default(0);
            $t->timestamps();
        });
        Schema::create('availability_rules', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->unsignedTinyInteger('weekday'); // 1 Senin sampai 7 Minggu
            $t->time('start_time');
            $t->time('end_time');
            $t->timestamps();
        });
        Schema::create('blocked_dates', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->date('date');
            $t->string('reason', 100)->nullable();
            $t->timestamps();
            $t->unique(['photographer_id', 'date']);
        });
        Schema::create('calendar_links', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->string('provider', 20);
            $t->string('external_id', 191);
            $t->timestamp('connected_at');
            $t->timestamps();
        });
        Schema::create('subscriptions', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->string('plan', 10); // bulanan, tahunan
            $t->unsignedBigInteger('price');
            $t->boolean('is_intro')->default(false);
            $t->timestamp('starts_at')->nullable();
            $t->timestamp('ends_at')->nullable();
            $t->string('status', 20)->default('menunggu_pembayaran'); // menunggu_pembayaran, aktif, berakhir, gagal
            $t->unsignedBigInteger('payment_id')->nullable();
            $t->timestamps();
        });
        Schema::create('vouchers', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->string('code', 30)->unique();
            $t->string('type', 10); // rupiah, persen
            $t->unsignedBigInteger('value');
            $t->unsignedBigInteger('min_order')->default(0);
            $t->unsignedInteger('quota');
            $t->unsignedInteger('used_count')->default(0);
            $t->date('valid_until');
            $t->boolean('one_per_customer')->default(true);
            $t->timestamps();
        });
        Schema::create('reply_templates', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->string('title', 60);
            $t->text('body');
            $t->unsignedSmallInteger('sort')->default(0);
            $t->timestamps();
        });
        Schema::create('auto_replies', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->unique()->constrained()->cascadeOnDelete();
            $t->boolean('enabled')->default(false);
            $t->time('start_time')->nullable();
            $t->time('end_time')->nullable();
            $t->text('body')->nullable();
            $t->timestamps();
        });
        Schema::create('branded_galleries', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->unique()->constrained()->cascadeOnDelete();
            $t->string('logo_path')->nullable();
            $t->string('color', 7)->default('#17171C');
            $t->string('name', 100);
            $t->timestamps();
        });
        Schema::create('badges', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->string('badge', 40);
            $t->timestamp('earned_at');
            $t->timestamps();
        });
        Schema::create('city_waitlist', function (Blueprint $t) {
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->foreignId('city_id')->constrained()->cascadeOnDelete();
            $t->timestamps();
            $t->primary(['photographer_id', 'city_id']);
        });
    }

    public function down(): void
    {
        foreach (['city_waitlist', 'badges', 'branded_galleries', 'auto_replies', 'reply_templates', 'vouchers', 'subscriptions', 'calendar_links', 'blocked_dates',
            'availability_rules', 'album_photos', 'albums', 'equipment', 'photographer_cities', 'photographer_services', 'bank_accounts', 'photographer_identities', 'photographers'] as $tabel) {
            Schema::dropIfExists($tabel);
        }
    }
};
