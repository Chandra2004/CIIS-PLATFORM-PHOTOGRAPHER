<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Foundation\Auth\User as Authenticatable;

// Admin terpisah dari users: masuk lewat undangan, password, dan Google Authenticator (ALUR 5.6).
class Admin extends Authenticatable
{
    protected $guarded = ['id'];

    protected $hidden = ['password', 'remember_token', 'totp_secret', 'backup_codes'];

    protected function casts(): array
    {
        return [
            'password' => 'hashed',
            'totp_secret' => 'encrypted',
            'backup_codes' => 'encrypted:array',
            'invite_expires_at' => 'datetime',
            'locked_until' => 'datetime',
            'last_login_at' => 'datetime',
        ];
    }

    /** Admin boleh masuk kalau sudah membuat password dan tidak sedang dikunci. */
    public function bolehMasuk(): bool
    {
        return $this->password !== null && ($this->locked_until === null || $this->locked_until->isPast());
    }

    /** Hak akses dari peran (ALUR 5.6), misalnya 'verifikasi'. */
    public function punyaHak(string $hak): bool
    {
        return $this->role?->permissions->contains('name', $hak) ?? false;
    }

    public function role(): BelongsTo
    {
        return $this->belongsTo(Role::class);
    }
}
