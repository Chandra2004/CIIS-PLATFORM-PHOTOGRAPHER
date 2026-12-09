<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// SCHEMA bagian 7: admin terpisah dari users, masuk lewat undangan, password, dan Google Authenticator.
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('roles', function (Blueprint $t) {
            $t->id();
            $t->string('name', 40)->unique(); // super_admin, admin_verifikasi, admin_keluhan
            $t->string('label', 60);
            $t->timestamps();
        });
        Schema::create('permissions', function (Blueprint $t) {
            $t->id();
            $t->string('name', 60)->unique();
            $t->string('label', 100);
            $t->timestamps();
        });
        Schema::create('role_permission', function (Blueprint $t) {
            $t->foreignId('role_id')->constrained()->cascadeOnDelete();
            $t->foreignId('permission_id')->constrained()->cascadeOnDelete();
            $t->primary(['role_id', 'permission_id']);
        });
        Schema::create('admins', function (Blueprint $t) {
            $t->id();
            $t->string('name', 100);
            $t->string('email', 150)->unique();
            $t->string('password')->nullable(); // kosong sampai undangan diterima
            $t->foreignId('role_id')->constrained();
            $t->text('totp_secret')->nullable(); // terenkripsi
            $t->text('backup_codes')->nullable(); // terenkripsi, JSON hash
            $t->foreignId('invited_by')->nullable()->constrained('admins')->nullOnDelete();
            $t->string('invite_token_hash', 64)->nullable()->unique();
            $t->timestamp('invite_expires_at')->nullable();
            $t->timestamp('locked_until')->nullable();
            $t->timestamp('last_login_at')->nullable();
            $t->rememberToken();
            $t->timestamps();
        });
        Schema::create('activity_logs', function (Blueprint $t) {
            $t->id();
            $t->foreignId('admin_id')->nullable()->constrained()->nullOnDelete();
            $t->string('action', 60);
            $t->string('subject_type', 60)->nullable();
            $t->unsignedBigInteger('subject_id')->nullable();
            $t->json('before')->nullable();
            $t->json('after')->nullable();
            $t->string('ip', 45)->nullable();
            $t->timestamp('created_at')->useCurrent(); // tanpa updated_at: log tidak bisa diubah
            $t->index(['subject_type', 'subject_id']);
        });
        Schema::create('saved_filters', function (Blueprint $t) {
            $t->id();
            $t->foreignId('admin_id')->constrained()->cascadeOnDelete();
            $t->string('page', 60);
            $t->string('name', 60);
            $t->json('query');
            $t->timestamps();
        });
        Schema::create('settings', function (Blueprint $t) {
            $t->id();
            $t->string('key', 80)->unique();
            $t->text('value');
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['settings', 'saved_filters', 'activity_logs', 'admins', 'role_permission', 'permissions', 'roles'] as $tabel) {
            Schema::dropIfExists($tabel);
        }
    }
};
