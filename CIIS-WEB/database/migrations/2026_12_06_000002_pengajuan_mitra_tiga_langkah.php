<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Pengajuan Mitra 3 langkah (keputusan 6 Des 2026): nama sesuai KTP diisi di langkah 1,
 * NIK, foto KTP, dan selfie di langkah 2. Draf bisa diisi tidak berurutan, jadi semua kolom boleh kosong sampai dikirim.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('photographer_identities', function (Blueprint $t) {
            $t->text('nik')->nullable()->change();
            $t->string('ktp_name', 100)->nullable()->change();
            $t->string('ktp_photo_path')->nullable()->change();
            $t->string('selfie_path')->nullable()->change();
        });
    }

    public function down(): void
    {
        // Tidak dibalik: draf lama bisa berisi baris tanpa NIK.
    }
};
