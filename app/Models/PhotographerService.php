<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PhotographerService extends Model
{
    protected $guarded = ['id'];

    public function photoType(): BelongsTo
    {
        return $this->belongsTo(PhotoType::class);
    }
}
