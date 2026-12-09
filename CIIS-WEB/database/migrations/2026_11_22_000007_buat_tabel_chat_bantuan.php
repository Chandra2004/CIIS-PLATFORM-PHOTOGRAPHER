<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// SCHEMA bagian 6 (chat, notifikasi, bantuan) dan sisa bagian 1 yang merujuk fotografer atau pesanan.
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('favorites', function (Blueprint $t) {
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->timestamps();
            $t->primary(['user_id', 'photographer_id']);
        });
        Schema::create('recent_views', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->foreignId('photographer_id')->constrained()->cascadeOnDelete();
            $t->timestamp('viewed_at');
            $t->index(['user_id', 'viewed_at']);
        });
        Schema::create('warnings', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained();
            $t->foreignId('order_id')->nullable()->constrained()->nullOnDelete();
            $t->string('reason');
            $t->foreignId('issued_by_admin_id')->nullable()->constrained('admins')->nullOnDelete();
            $t->timestamp('expires_at'); // 3 bulan
            $t->timestamps();
            $t->index(['user_id', 'expires_at']);
        });
        Schema::create('conversations', function (Blueprint $t) {
            $t->id();
            $t->foreignId('customer_id')->constrained('users');
            $t->foreignId('photographer_id')->constrained();
            $t->foreignId('order_id')->nullable()->constrained()->nullOnDelete();
            $t->timestamps();
            $t->index(['customer_id', 'photographer_id']);
        });
        Schema::create('messages', function (Blueprint $t) {
            $t->id();
            $t->foreignId('conversation_id')->constrained()->cascadeOnDelete();
            $t->foreignId('sender_id')->constrained('users');
            $t->string('type', 10)->default('teks'); // teks, foto, lokasi, sistem
            $t->text('body')->nullable();
            $t->string('attachment_path')->nullable();
            $t->decimal('lat', 10, 7)->nullable();
            $t->decimal('lng', 10, 7)->nullable();
            $t->string('blocked_reason', 20)->nullable(); // nomor_hp, link_luar, kata_kasar
            $t->timestamp('read_at')->nullable();
            $t->timestamps();
            $t->index(['conversation_id', 'created_at']);
        });
        Schema::create('blocks', function (Blueprint $t) {
            $t->foreignId('blocker_id')->constrained('users')->cascadeOnDelete();
            $t->foreignId('blocked_id')->constrained('users')->cascadeOnDelete();
            $t->timestamps();
            $t->primary(['blocker_id', 'blocked_id']);
        });
        Schema::create('reports', function (Blueprint $t) {
            $t->id();
            $t->foreignId('reporter_id')->constrained('users');
            $t->string('target_type', 20); // pengguna, ulasan, chat, fotografer
            $t->unsignedBigInteger('target_id');
            $t->string('reason');
            $t->string('status', 20)->default('baru'); // baru, ditindak, diabaikan
            $t->timestamps();
        });
        Schema::create('notifications', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('app', 10); // ciis, mitra
            $t->string('tab', 10); // transaksi, info
            $t->string('type', 40);
            $t->string('title', 100);
            $t->string('body');
            $t->json('data')->nullable();
            $t->timestamp('read_at')->nullable();
            $t->timestamps();
            $t->index(['user_id', 'app', 'read_at']);
        });
        Schema::create('support_tickets', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained();
            $t->string('app', 10);
            $t->string('subject', 150);
            $t->string('source', 20); // asisten, bantuan
            $t->string('status', 20)->default('baru'); // baru, dibantu, selesai
            $t->foreignId('assigned_admin_id')->nullable()->constrained('admins')->nullOnDelete();
            $t->timestamps();
        });
        Schema::create('ticket_messages', function (Blueprint $t) {
            $t->id();
            $t->foreignId('ticket_id')->constrained('support_tickets')->cascadeOnDelete();
            $t->string('sender_type', 10); // pengguna, admin
            $t->unsignedBigInteger('sender_id');
            $t->text('body');
            $t->timestamps();
        });
        Schema::create('help_articles', function (Blueprint $t) {
            $t->id();
            $t->string('app', 10); // ciis, mitra, semua
            $t->string('title', 150);
            $t->text('body');
            $t->string('keywords')->nullable();
            $t->boolean('is_published')->default(true);
            $t->timestamps();
        });
        Schema::create('article_feedback', function (Blueprint $t) {
            $t->id();
            $t->foreignId('article_id')->constrained('help_articles')->cascadeOnDelete();
            $t->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $t->boolean('helpful');
            $t->timestamps();
        });
        Schema::create('announcements', function (Blueprint $t) {
            $t->id();
            $t->string('title', 100);
            $t->text('body');
            $t->string('target_app', 10); // ciis, mitra, semua
            $t->foreignId('target_city_id')->nullable()->constrained('cities')->nullOnDelete();
            $t->timestamp('publish_at')->nullable();
            $t->timestamp('published_at')->nullable();
            $t->timestamps();
        });
        Schema::create('whats_new', function (Blueprint $t) {
            $t->id();
            $t->string('app', 10);
            $t->string('version', 20);
            $t->json('items');
            $t->timestamps();
        });
        Schema::create('surveys', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('app', 10);
            $t->unsignedTinyInteger('score');
            $t->string('reason')->nullable();
            $t->timestamps();
        });
        Schema::create('city_requests', function (Blueprint $t) {
            $t->id();
            $t->string('email', 150);
            $t->string('city_name', 60);
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['city_requests', 'surveys', 'whats_new', 'announcements', 'article_feedback', 'help_articles', 'ticket_messages', 'support_tickets', 'notifications',
            'reports', 'blocks', 'messages', 'conversations', 'warnings', 'recent_views', 'favorites'] as $tabel) {
            Schema::dropIfExists($tabel);
        }
    }
};
