<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Pengganti migrasi users bawaan Laravel: Ciis masuk dengan nomor HP dan OTP, tanpa password (SCHEMA bagian 1).
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('users', function (Blueprint $t) {
            $t->id();
            $t->string('phone', 20)->nullable()->unique(); // kosong setelah data pribadi dihapus
            $t->timestamp('phone_verified_at')->nullable();
            $t->string('name', 100)->nullable();
            $t->string('email', 150)->nullable()->index();
            $t->timestamp('email_verified_at')->nullable();
            $t->string('avatar_path')->nullable();
            $t->string('google_id', 64)->nullable()->unique();
            $t->string('status', 20)->default('aktif'); // aktif, dibekukan
            $t->timestamp('frozen_until')->nullable();
            $t->timestamp('locked_until')->nullable();
            $t->timestamp('deletion_requested_at')->nullable();
            $t->timestamps();
        });

        // Session web Mitra, keluar otomatis setelah 7 hari tidak aktif.
        Schema::create('sessions', function (Blueprint $t) {
            $t->string('id')->primary();
            $t->foreignId('user_id')->nullable()->index();
            $t->string('ip_address', 45)->nullable();
            $t->text('user_agent')->nullable();
            $t->longText('payload');
            $t->integer('last_activity')->index();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sessions');
        Schema::dropIfExists('users');
    }
};
