<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class SearchHistory extends Model
{
    protected $table = 'search_history';

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['event_date' => 'date'];
    }

    public function city(): BelongsTo
    {
        return $this->belongsTo(City::class);
    }
}
