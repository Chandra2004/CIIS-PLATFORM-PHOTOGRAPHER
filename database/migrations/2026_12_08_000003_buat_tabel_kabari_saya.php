<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Kabari saya di Hasil kosong (SCHEMA availability_alerts). Push dikirim setelah notifikasi dipasang (Tahap 2).
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('availability_alerts', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->foreignId('category_id')->nullable()->constrained();
            $t->foreignId('city_id')->constrained();
            $t->date('event_date');
            $t->timestamp('notified_at')->nullable();
            $t->timestamps();
            $t->unique(['user_id', 'category_id', 'city_id', 'event_date'], 'kabari_saya_unik');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('availability_alerts');
    }
};
