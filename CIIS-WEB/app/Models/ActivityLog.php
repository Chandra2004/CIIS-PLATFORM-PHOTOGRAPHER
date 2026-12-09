<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

/** Log aktivitas admin: hanya bisa ditambah, tidak pernah diubah atau dihapus (RULES 10.5). */
class ActivityLog extends Model
{
    public const UPDATED_AT = null;

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['before' => 'array', 'after' => 'array'];
    }

    public static function catat(?Admin $admin, string $aksi, ?Model $subjek = null, ?array $sebelum = null, ?array $sesudah = null): self
    {
        return self::create([
            'admin_id' => $admin?->id,
            'action' => $aksi,
            'subject_type' => $subjek ? class_basename($subjek) : null,
            'subject_id' => $subjek?->getKey(),
            'before' => $sebelum,
            'after' => $sesudah,
            'ip' => request()->ip(),
        ]);
    }
}
