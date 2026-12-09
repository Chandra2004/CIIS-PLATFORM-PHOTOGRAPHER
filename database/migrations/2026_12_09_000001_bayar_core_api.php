<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Snap diganti Midtrans Core API (9 Des): token Snap tidak dipakai lagi, yang disimpan id transaksi Midtrans.
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('payments', fn (Blueprint $t) => $t->renameColumn('snap_token', 'transaction_id'));
    }

    public function down(): void
    {
        Schema::table('payments', fn (Blueprint $t) => $t->renameColumn('transaction_id', 'snap_token'));
    }
};
