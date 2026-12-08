<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PhotoType extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['requires_flash' => 'boolean', 'requires_backup' => 'boolean'];
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }
}
