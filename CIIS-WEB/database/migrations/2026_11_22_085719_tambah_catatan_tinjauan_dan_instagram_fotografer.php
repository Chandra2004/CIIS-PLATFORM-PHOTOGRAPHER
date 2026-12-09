<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Alasan penolakan per bagian pengajuan (ALUR 4.1 dan 5.3), Instagram opsional, dan waktu pengajuan dikirim. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('photographers', function (Blueprint $t) {
            $t->json('review_notes')->nullable()->after('application_status');
            $t->timestamp('submitted_at')->nullable()->after('review_notes');
            $t->string('instagram', 60)->nullable()->after('style');
            $t->foreignId('home_city_id')->nullable()->after('district_id')->constrained('cities')->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('photographers', function (Blueprint $t) {
            $t->dropConstrainedForeignId('home_city_id');
            $t->dropColumn(['review_notes', 'submitted_at', 'instagram']);
        });
    }
};
