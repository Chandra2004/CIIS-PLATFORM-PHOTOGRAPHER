<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// SCHEMA bagian 5: hari sesi, foto, keluhan, ulasan.
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('session_trackings', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->unique()->constrained()->cascadeOnDelete();
            $t->timestamp('departed_at')->nullable();
            $t->timestamp('arrived_at')->nullable();
            $t->decimal('arrived_lat', 10, 7)->nullable();
            $t->decimal('arrived_lng', 10, 7)->nullable();
            $t->timestamp('met_confirmed_at')->nullable();
            $t->boolean('mock_location_detected')->default(false);
            $t->timestamps();
        });
        Schema::create('location_pings', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->decimal('lat', 10, 7);
            $t->decimal('lng', 10, 7);
            $t->timestamp('recorded_at');
            $t->index(['order_id', 'recorded_at']);
        });
        Schema::create('order_photos', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->string('kind', 10); // mentah, edit
            $t->string('original_path')->nullable(); // dikosongkan saat masa simpan habis
            $t->string('preview_path')->nullable();
            $t->string('thumb_path')->nullable();
            $t->string('filename', 150);
            $t->unsignedBigInteger('bytes');
            $t->unsignedSmallInteger('width')->nullable();
            $t->unsignedSmallInteger('height')->nullable();
            $t->char('sha256', 64);
            $t->string('source', 10); // aplikasi, web
            $t->boolean('resized')->default(false);
            $t->timestamp('taken_at')->nullable();
            $t->decimal('exif_lat', 10, 7)->nullable();
            $t->decimal('exif_lng', 10, 7)->nullable();
            $t->boolean('selected')->default(false);
            $t->timestamp('expires_at')->nullable();
            $t->timestamps();
            $t->unique(['order_id', 'kind', 'sha256']);
        });
        Schema::create('photo_uploads', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->foreignId('photographer_id')->constrained();
            $t->string('kind', 10);
            $t->string('filename', 150);
            $t->unsignedBigInteger('bytes');
            $t->char('sha256', 64);
            $t->string('storage_upload_id', 191)->nullable();
            $t->unsignedSmallInteger('parts_done')->default(0);
            $t->string('status', 20)->default('berjalan'); // berjalan, selesai, ditolak, dibatalkan
            $t->string('reject_reason', 40)->nullable();
            $t->timestamp('expires_at');
            $t->timestamps();
        });
        Schema::create('complaints', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained();
            $t->string('reason', 40);
            $t->text('description');
            $t->string('status', 20)->default('aktif'); // aktif, selesai
            $t->string('decision', 20)->nullable(); // perbaiki, refund_sebagian, refund_penuh, tolak
            $t->unsignedBigInteger('refund_amount')->nullable();
            $t->timestamp('due_at');
            $t->foreignId('decided_by_admin_id')->nullable()->constrained('admins')->nullOnDelete();
            $t->timestamps();
        });
        Schema::create('complaint_evidence', function (Blueprint $t) {
            $t->id();
            $t->foreignId('complaint_id')->constrained()->cascadeOnDelete();
            $t->string('path');
            $t->string('note')->nullable();
            $t->timestamps();
        });
        Schema::create('reviews', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->unique()->constrained();
            $t->foreignId('customer_id')->constrained('users');
            $t->foreignId('photographer_id')->constrained();
            $t->unsignedTinyInteger('rating');
            $t->text('body')->nullable();
            $t->json('compliments')->nullable();
            $t->text('reply')->nullable();
            $t->timestamp('replied_at')->nullable();
            $t->boolean('is_hidden')->default(false);
            $t->timestamp('editable_until');
            $t->timestamps();
            $t->index(['photographer_id', 'is_hidden']);
        });
        Schema::create('review_photos', function (Blueprint $t) {
            $t->id();
            $t->foreignId('review_id')->constrained()->cascadeOnDelete();
            $t->string('path');
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['review_photos', 'reviews', 'complaint_evidence', 'complaints', 'photo_uploads', 'order_photos', 'location_pings', 'session_trackings'] as $tabel) {
            Schema::dropIfExists($tabel);
        }
    }
};
