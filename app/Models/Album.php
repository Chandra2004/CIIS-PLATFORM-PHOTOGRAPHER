<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Album extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['taken_month' => 'date'];
    }

    public function photos(): HasMany
    {
        return $this->hasMany(AlbumPhoto::class)->orderBy('sort');
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }
}
