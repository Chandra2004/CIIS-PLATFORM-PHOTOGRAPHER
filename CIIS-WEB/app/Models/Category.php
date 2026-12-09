<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Category extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['is_active' => 'boolean', 'min_duration_hours' => 'integer'];
    }

    public function photoTypes(): HasMany
    {
        return $this->hasMany(PhotoType::class);
    }
}
