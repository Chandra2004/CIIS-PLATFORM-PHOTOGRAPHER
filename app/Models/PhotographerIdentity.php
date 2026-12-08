<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

// Foto KTP dan selfie hanya dibuka admin. NIK dienkripsi.
class PhotographerIdentity extends Model
{
    protected $guarded = ['id'];

    protected $hidden = ['nik'];

    protected function casts(): array
    {
        return ['nik' => 'encrypted', 'liveness_passed_at' => 'datetime'];
    }
}
