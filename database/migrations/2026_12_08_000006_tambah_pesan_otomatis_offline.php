<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Pesan otomatis saat Offline atau Istirahat (ALUR 4.1a, desain M213). Sakelar terpisah supaya isi pesan
// tidak hilang saat dimatikan. Kiriman ke chat menyusul bersama fitur chat di Tahap 2.
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('photographers', function (Blueprint $t) {
            $t->boolean('auto_reply_offline_on')->default(true);
            $t->string('auto_reply_offline', 300)
                ->default('Halo, terima kasih sudah menghubungi. Saya sedang tidak aktif dan akan membalas paling lambat besok pagi.');
        });
    }

    public function down(): void
    {
        Schema::table('photographers', fn (Blueprint $t) => $t->dropColumn(['auto_reply_offline_on', 'auto_reply_offline']));
    }
};
