<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;

class HomeBanner extends Model
{
    protected $guarded = ['id'];

    protected $attributes = ['is_active' => true];

    protected function casts(): array
    {
        return ['is_active' => 'boolean', 'starts_at' => 'datetime', 'ends_at' => 'datetime'];
    }

    /** Banner yang tampil sekarang untuk kota ini: aktif, dalam jadwal, dan untuk semua kota atau kota itu. */
    public function scopeTampil(Builder $q, ?int $kota): Builder
    {
        return $q->where('is_active', true)
            ->where(fn ($w) => $w->whereNull('starts_at')->orWhere('starts_at', '<=', now()))
            ->where(fn ($w) => $w->whereNull('ends_at')->orWhere('ends_at', '>', now()))
            ->where(fn ($w) => $w->whereNull('target_city_id')->when($kota, fn ($w) => $w->orWhere('target_city_id', $kota)))
            ->orderBy('sort')->orderBy('id');
    }
}
