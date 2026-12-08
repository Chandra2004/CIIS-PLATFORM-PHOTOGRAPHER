<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Pesan otomatis saat Offline (ALUR 4.1a). Null = dimatikan. Kirimannya ke chat menyusul di Tahap 2.
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('photographers', function (Blueprint $t) {
            $t->string('auto_reply_offline', 300)->nullable()->default('Saya sedang offline. Saya balas besok pagi ya.');
        });
    }

    public function down(): void
    {
        Schema::table('photographers', fn (Blueprint $t) => $t->dropColumn('auto_reply_offline'));
    }
};
