<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Alasan "Minta ubah" dari admin di antrean Periksa paket, tampil di aplikasi Mitra (ALUR 5.3).
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('packages', fn (Blueprint $t) => $t->string('review_note', 200)->nullable()->after('review_status'));
    }

    public function down(): void
    {
        Schema::table('packages', fn (Blueprint $t) => $t->dropColumn('review_note'));
    }
};
