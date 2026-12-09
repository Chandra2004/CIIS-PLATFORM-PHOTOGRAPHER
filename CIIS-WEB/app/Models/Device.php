<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

// Satu baris per HP per aplikasi, dipakai untuk Perangkat yang sedang masuk.
class Device extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['biometric_enabled' => 'boolean', 'last_active_at' => 'datetime'];
    }
}
