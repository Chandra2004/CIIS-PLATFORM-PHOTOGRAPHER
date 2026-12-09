<?php

namespace App\Models;

use App\Enums\StatusPengajuan;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Laravel\Sanctum\HasApiTokens;

// Satu akun untuk Ciis dan Ciis Mitra. Masuk dengan nomor HP dan OTP, tanpa password.
// Peran fotografer ditentukan oleh baris di tabel photographers.
class User extends Authenticatable
{
    use HasApiTokens;

    /** @var list<string> */
    protected $fillable = ['phone', 'phone_verified_at', 'name', 'email', 'email_verified_at', 'avatar_path', 'google_id', 'status', 'frozen_until', 'locked_until', 'deletion_requested_at'];

    protected function casts(): array
    {
        return [
            'phone_verified_at' => 'datetime',
            'email_verified_at' => 'datetime',
            'frozen_until' => 'datetime',
            'locked_until' => 'datetime',
            'deletion_requested_at' => 'datetime',
        ];
    }

    public function photographer(): HasOne
    {
        return $this->hasOne(Photographer::class);
    }

    public function devices(): HasMany
    {
        return $this->hasMany(Device::class);
    }

    public function favorites(): BelongsToMany
    {
        return $this->belongsToMany(Photographer::class, 'favorites')->withTimestamps();
    }

    public function recentViews(): HasMany
    {
        return $this->hasMany(RecentView::class);
    }

    public function searchHistory(): HasMany
    {
        return $this->hasMany(SearchHistory::class);
    }

    public function isMitra(): bool
    {
        return $this->photographer?->application_status === StatusPengajuan::Disetujui;
    }
}
