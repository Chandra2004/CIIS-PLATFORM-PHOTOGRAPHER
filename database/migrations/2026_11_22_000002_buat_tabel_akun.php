<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// SCHEMA bagian 1: akun (selain users dan sessions, yang ada di migrasi 0001_01_01_000000).
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('devices', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('app', 20); // ciis, mitra, web_mitra
            $t->string('name', 100);
            $t->string('city', 60)->nullable();
            $t->string('fcm_token')->nullable();
            $t->boolean('biometric_enabled')->default(false);
            $t->timestamp('last_active_at')->nullable();
            $t->timestamps();
            $t->index(['user_id', 'app']);
        });
        Schema::table('personal_access_tokens', function (Blueprint $t) {
            $t->foreignId('device_id')->nullable()->after('tokenable_id')->constrained()->cascadeOnDelete();
        });
        Schema::create('web_login_requests', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->nullable()->constrained()->cascadeOnDelete();
            $t->string('method', 10); // qr, nomor, otp
            $t->string('qr_token_hash', 64)->nullable()->unique();
            $t->unsignedTinyInteger('match_number')->nullable();
            $t->string('browser', 100)->nullable();
            $t->string('city', 60)->nullable();
            $t->string('ip', 45)->nullable();
            $t->string('status', 20)->default('menunggu'); // menunggu, disetujui, ditolak, kedaluwarsa, dipakai
            $t->foreignId('approved_device_id')->nullable()->constrained('devices')->nullOnDelete();
            $t->timestamp('expires_at');
            $t->timestamps();
        });
        Schema::create('otp_requests', function (Blueprint $t) {
            $t->id();
            $t->string('phone', 20);
            $t->string('purpose', 20); // masuk, ganti_nomor, pulihkan, hapus_akun, rekening
            $t->string('code_hash');
            $t->string('channel', 10); // whatsapp, sms
            $t->unsignedTinyInteger('attempts')->default(0);
            $t->timestamp('expires_at');
            $t->timestamp('used_at')->nullable();
            $t->string('device_fingerprint', 100)->nullable();
            $t->string('ip', 45)->nullable();
            $t->timestamps();
            $t->index(['phone', 'created_at']);
            $t->index(['device_fingerprint', 'created_at']);
        });
        Schema::create('email_tokens', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('type', 20); // verifikasi, pulihkan, ganti_email
            $t->string('new_email', 150)->nullable();
            $t->string('token_hash', 64)->unique();
            $t->timestamp('expires_at');
            $t->timestamp('used_at')->nullable();
            $t->timestamps();
        });
        Schema::create('saved_addresses', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('label', 60);
            $t->string('address');
            $t->decimal('lat', 10, 7);
            $t->decimal('lng', 10, 7);
            $t->timestamps();
        });
        Schema::create('search_history', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('query', 100)->nullable();
            $t->foreignId('category_id')->nullable()->constrained()->nullOnDelete();
            $t->foreignId('city_id')->nullable()->constrained()->nullOnDelete();
            $t->date('event_date')->nullable();
            $t->timestamps();
        });
        Schema::create('data_exports', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('status', 20)->default('diproses'); // diproses, siap, kedaluwarsa
            $t->string('file_path')->nullable();
            $t->timestamp('expires_at')->nullable();
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['data_exports', 'search_history', 'saved_addresses', 'email_tokens', 'otp_requests', 'web_login_requests'] as $tabel) {
            Schema::dropIfExists($tabel);
        }
        Schema::table('personal_access_tokens', fn (Blueprint $t) => $t->dropConstrainedForeignId('device_id'));
        Schema::dropIfExists('devices');
    }
};
