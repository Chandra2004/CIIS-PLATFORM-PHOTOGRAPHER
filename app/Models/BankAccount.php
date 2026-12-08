<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

// Nomor rekening dienkripsi; yang ditampilkan hanya 4 digit terakhir (contoh BCA •••• 4821).
class BankAccount extends Model
{
    protected $guarded = ['id'];

    protected $hidden = ['account_number'];

    protected function casts(): array
    {
        return ['account_number' => 'encrypted', 'name_matches_ktp' => 'boolean', 'verified_at' => 'datetime'];
    }
}
