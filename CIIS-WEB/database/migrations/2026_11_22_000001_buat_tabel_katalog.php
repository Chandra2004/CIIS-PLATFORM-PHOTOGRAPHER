<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// SCHEMA bagian 3: katalog kategori, jenis foto, kota, kecamatan.
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('categories', function (Blueprint $t) {
            $t->id();
            $t->string('name', 60);
            $t->string('icon', 60)->nullable();
            $t->unsignedSmallInteger('sort')->default(0);
            $t->boolean('is_active')->default(true);
            $t->timestamps();
        });
        Schema::create('photo_types', function (Blueprint $t) {
            $t->id();
            $t->foreignId('category_id')->constrained();
            $t->string('name', 60);
            $t->boolean('requires_flash')->default(false);
            $t->boolean('requires_backup')->default(false);
            $t->timestamps();
        });
        Schema::create('cities', function (Blueprint $t) {
            $t->id();
            $t->string('name', 60)->unique();
            $t->string('status', 20)->default('segera_hadir'); // aktif, segera_hadir
            $t->unsignedSmallInteger('min_photographers')->default(15);
            $t->timestamps();
        });
        Schema::create('districts', function (Blueprint $t) {
            $t->id();
            $t->foreignId('city_id')->constrained();
            $t->string('name', 80);
            $t->decimal('lat', 10, 7);
            $t->decimal('lng', 10, 7);
            $t->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('districts');
        Schema::dropIfExists('cities');
        Schema::dropIfExists('photo_types');
        Schema::dropIfExists('categories');
    }
};
