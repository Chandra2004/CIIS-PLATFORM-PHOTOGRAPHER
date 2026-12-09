<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// SCHEMA bagian 4: pesanan dan uang. Nilai status pesanan di SCHEMA bagian 8.
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('orders', function (Blueprint $t) {
            $t->id();
            $t->string('code', 20)->unique(); // contoh P-2611-0412
            $t->foreignId('customer_id')->constrained('users');
            $t->foreignId('photographer_id')->constrained();
            $t->foreignId('photo_type_id')->constrained();
            $t->date('event_date');
            $t->time('start_time');
            $t->unsignedTinyInteger('duration_hours');
            $t->time('end_time');
            $t->string('location_text');
            $t->decimal('lat', 10, 7);
            $t->decimal('lng', 10, 7);
            $t->text('note')->nullable();
            $t->boolean('portfolio_allowed')->default(false);
            $t->unsignedBigInteger('price_per_hour');
            $t->unsignedBigInteger('subtotal');
            $t->foreignId('voucher_id')->nullable()->constrained()->nullOnDelete();
            $t->unsignedBigInteger('discount')->default(0);
            $t->unsignedBigInteger('total');
            $t->unsignedSmallInteger('edit_quota');
            $t->string('status', 30)->default('menunggu_pembayaran');
            $t->timestamp('hold_expires_at')->nullable();
            $t->timestamp('confirmed_at')->nullable();
            $t->timestamp('session_done_at')->nullable();
            $t->timestamp('accepted_at')->nullable();
            $t->string('cancelled_by', 20)->nullable(); // pelanggan, fotografer, sistem, admin
            $t->string('cancel_reason')->nullable();
            $t->string('refund_rule', 40)->nullable();
            $t->timestamps();
            $t->index(['photographer_id', 'event_date', 'status']);
            $t->index(['customer_id', 'status']);
        });
        Schema::create('order_events', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->string('status', 30);
            $t->string('actor_type', 20); // pelanggan, fotografer, sistem, admin
            $t->unsignedBigInteger('actor_id')->nullable();
            $t->json('meta')->nullable();
            $t->timestamps();
        });
        Schema::create('voucher_uses', function (Blueprint $t) {
            $t->id();
            $t->foreignId('voucher_id')->constrained()->cascadeOnDelete();
            $t->foreignId('order_id')->unique()->constrained()->cascadeOnDelete();
            $t->foreignId('user_id')->constrained();
            $t->timestamps();
        });
        Schema::create('payments', function (Blueprint $t) {
            $t->id();
            $t->string('payable_type', 20); // order, subscription, tip
            $t->unsignedBigInteger('payable_id');
            $t->string('midtrans_order_id', 60)->unique();
            $t->string('snap_token', 100)->nullable();
            $t->string('method', 30)->nullable();
            $t->unsignedBigInteger('amount');
            $t->unsignedBigInteger('fee')->default(0);
            $t->string('status', 20)->default('pending'); // pending, settlement, expire, deny, refund
            $t->timestamp('paid_at')->nullable();
            $t->json('raw')->nullable();
            $t->timestamps();
            $t->index(['payable_type', 'payable_id']);
        });
        Schema::create('refunds', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained();
            $t->unsignedBigInteger('amount');
            $t->string('reason', 60);
            $t->string('status', 20)->default('diajukan'); // diajukan, disetujui, dikirim, masuk, gagal
            $t->string('method', 20); // midtrans, transfer_manual
            $t->text('refund_account')->nullable(); // terenkripsi
            $t->string('proof_pdf_path')->nullable();
            $t->foreignId('processed_by_admin_id')->nullable()->constrained('admins')->nullOnDelete();
            $t->timestamps();
        });
        Schema::create('tips', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained();
            $t->unsignedBigInteger('amount');
            $t->foreignId('payment_id')->nullable()->constrained()->nullOnDelete();
            $t->timestamps();
        });
        Schema::create('payouts', function (Blueprint $t) {
            $t->id();
            $t->foreignId('photographer_id')->constrained();
            $t->date('period_start');
            $t->date('period_end');
            $t->unsignedBigInteger('gross');
            $t->unsignedBigInteger('transfer_fee')->default(5000);
            $t->unsignedBigInteger('net');
            $t->string('status', 20)->default('akan_cair'); // akan_cair, diproses, cair, gagal
            $t->string('method', 10)->default('payouts'); // payouts, manual
            $t->string('payout_reference', 100)->nullable();
            $t->timestamp('paid_at')->nullable();
            $t->string('proof_pdf_path')->nullable();
            $t->timestamps();
        });
        Schema::create('payout_items', function (Blueprint $t) {
            $t->id();
            $t->foreignId('payout_id')->constrained()->cascadeOnDelete();
            $t->foreignId('order_id')->constrained();
            $t->unsignedBigInteger('amount');
            $t->timestamps();
        });
        Schema::create('reschedules', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->string('requested_by', 20); // pelanggan, fotografer
            $t->string('reason', 20); // pribadi, hujan, darurat
            $t->date('new_date');
            $t->time('new_start_time');
            $t->string('status', 20)->default('menunggu'); // menunggu, disetujui, ditolak
            $t->timestamp('decided_at')->nullable();
            $t->timestamps();
        });
        Schema::create('emergency_cancellations', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained();
            $t->foreignId('photographer_id')->constrained();
            $t->string('proof_path');
            $t->string('status', 20)->default('diperiksa'); // diperiksa, diterima, ditolak
            $t->foreignId('reviewed_by_admin_id')->nullable()->constrained('admins')->nullOnDelete();
            $t->timestamps();
        });
        Schema::create('replacement_offers', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->foreignId('photographer_id')->constrained();
            $t->string('status', 20)->default('ditawarkan'); // ditawarkan, diterima, ditolak
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['replacement_offers', 'emergency_cancellations', 'reschedules', 'payout_items', 'payouts', 'tips', 'refunds', 'payments', 'voucher_uses', 'order_events', 'orders'] as $tabel) {
            Schema::dropIfExists($tabel);
        }
    }
};
