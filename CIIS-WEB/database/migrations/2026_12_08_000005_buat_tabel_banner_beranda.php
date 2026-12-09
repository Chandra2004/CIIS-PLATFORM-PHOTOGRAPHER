<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Banner Beranda dari admin (SCHEMA home_banners). Halaman admin untuk mengelolanya masuk Tahap 4; Tahap 1 mengisi dari seeder.
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('home_banners', function (Blueprint $t) {
            $t->id();
            $t->string('title', 60);
            $t->string('body', 120)->nullable();
            $t->string('image_path');
            $t->string('action', 20); // hasil, kategori, akhir_pekan, link
            $t->string('action_value')->nullable();
            $t->string('button_label', 24)->default('Lihat fotografer');
            $t->foreignId('target_city_id')->nullable()->constrained('cities')->nullOnDelete();
            $t->unsignedSmallInteger('sort')->default(0);
            $t->timestamp('starts_at')->nullable();
            $t->timestamp('ends_at')->nullable();
            $t->boolean('is_active')->default(true);
            $t->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('home_banners');
    }
};
