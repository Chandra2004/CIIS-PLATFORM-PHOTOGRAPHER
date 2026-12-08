<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** Paket fotografer per kategori: harga tetap, durasi, dan jumlah foto edit (RULES bagian 2). */
class Package extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['is_active' => 'boolean'];
    }

    public function photographer(): BelongsTo
    {
        return $this->belongsTo(Photographer::class);
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    /** Bentuk paket untuk aplikasi pelanggan dan Mitra. */
    public function data(): array
    {
        return [
            'id' => $this->id, 'category_id' => $this->category_id, 'name' => $this->name, 'price' => (int) $this->price,
            'duration_hours' => (int) $this->duration_hours, 'edit_count' => (int) $this->edit_count, 'note' => $this->note,
            'is_active' => $this->is_active, 'review_status' => $this->review_status, 'review_note' => $this->review_note,
        ];
    }
}
