<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Voucher extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['valid_until' => 'date', 'one_per_customer' => 'boolean'];
    }

    public function uses(): HasMany
    {
        return $this->hasMany(VoucherUse::class);
    }

    /** Potongan untuk subtotal ini (persen dibulatkan ke bawah, tidak melebihi subtotal). */
    public function potongan(int $subtotal): int
    {
        $p = $this->type === 'persen' ? intdiv($subtotal * (int) $this->value, 100) : (int) $this->value;

        return min($p, $subtotal);
    }

    /** Label singkat untuk daftar voucher, misalnya "Hemat Rp50.000" atau "Hemat 10%". */
    public function label(): string
    {
        return $this->type === 'persen' ? "Hemat {$this->value}%" : 'Hemat Rp'.number_format((int) $this->value, 0, ',', '.');
    }
}
