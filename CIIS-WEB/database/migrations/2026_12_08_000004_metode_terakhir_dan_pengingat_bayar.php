<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Metode bayar terakhir terpilih di Ringkasan (RULES 48) dan penanda email "Selesaikan pembayaranmu" (ALUR 3.7).
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', fn (Blueprint $t) => $t->string('last_payment_method', 30)->nullable()->after('locked_until'));
        Schema::table('orders', fn (Blueprint $t) => $t->timestamp('payment_reminded_at')->nullable()->after('hold_expires_at'));
    }

    public function down(): void
    {
        Schema::table('users', fn (Blueprint $t) => $t->dropColumn('last_payment_method'));
        Schema::table('orders', fn (Blueprint $t) => $t->dropColumn('payment_reminded_at'));
    }
};
