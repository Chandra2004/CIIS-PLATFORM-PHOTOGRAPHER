<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

// Komisi Ciis disimpan saat pesanan dibuat, supaya perubahan persen atau status Pro tidak mengubah pesanan lama (RULES 106).
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $t) {
            $t->unsignedTinyInteger('commission_rate')->default(0)->after('total');
            $t->unsignedInteger('commission_amount')->default(0)->after('commission_rate');
            $t->unsignedInteger('photographer_net')->default(0)->after('commission_amount');
        });
        DB::table('orders')->update(['photographer_net' => DB::raw('total')]);
    }

    public function down(): void
    {
        Schema::table('orders', fn (Blueprint $t) => $t->dropColumn(['commission_rate', 'commission_amount', 'photographer_net']));
    }
};
