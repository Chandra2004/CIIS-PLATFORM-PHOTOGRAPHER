<?php

namespace App\Models;

use App\Enums\StatusPengajuan;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Photographer extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return [
            'application_status' => StatusPengajuan::class,
            'review_notes' => 'array',
            'submitted_at' => 'datetime',
            'own_camera_confirmed_at' => 'datetime',
            'is_online' => 'boolean',
            'is_experienced' => 'boolean',
            'rating_avg' => 'decimal:2',
            'pro_until' => 'datetime',
            'frozen_until' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function district(): BelongsTo
    {
        return $this->belongsTo(District::class);
    }

    public function services(): HasMany
    {
        return $this->hasMany(PhotographerService::class);
    }

    public function packages(): HasMany
    {
        return $this->hasMany(Package::class)->orderBy('sort')->orderBy('price');
    }

    /** Paket aktif yang boleh dipesan pelanggan. */
    public function activePackages(): HasMany
    {
        return $this->packages()->where('is_active', true);
    }

    /** Syarat tampil di pencarian dan menyalakan Online (RULES bagian 4): paket aktif dan rekening. */
    public function syaratTampil(): array
    {
        return [
            'paket' => $this->activePackages()->exists(),
            'rekening' => (bool) $this->bankAccount?->verified_at,
        ];
    }

    public function cities(): BelongsToMany
    {
        return $this->belongsToMany(City::class, 'photographer_cities');
    }

    public function albums(): HasMany
    {
        return $this->hasMany(Album::class);
    }

    public function availabilityRules(): HasMany
    {
        return $this->hasMany(AvailabilityRule::class);
    }

    public function equipment(): HasMany
    {
        return $this->hasMany(Equipment::class);
    }

    public function identity(): HasOne
    {
        return $this->hasOne(PhotographerIdentity::class);
    }

    public function bankAccount(): HasOne
    {
        return $this->hasOne(BankAccount::class)->latestOfMany();
    }

    public function homeCity(): BelongsTo
    {
        return $this->belongsTo(City::class, 'home_city_id');
    }

    public function blockedDates(): HasMany
    {
        return $this->hasMany(BlockedDate::class);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(Review::class);
    }

    public function isPro(): bool
    {
        return $this->pro_until !== null && $this->pro_until->isFuture();
    }
}
