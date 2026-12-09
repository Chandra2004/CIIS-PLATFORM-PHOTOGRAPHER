<?php

namespace App\Models;

use App\Enums\StatusPesanan;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Order extends Model
{
    protected $guarded = ['id'];

    /** Status yang masih memakai jam fotografer (ALUR 6.1). Menunggu pembayaran hanya selama masa tahan. */
    public const MEMAKAI_JADWAL = ['menunggu_pembayaran', 'menunggu_konfirmasi', 'terjadwal', 'menunggu_foto', 'pilih_foto', 'sedang_diedit', 'foto_siap', 'dalam_keluhan', 'selesai'];

    protected function casts(): array
    {
        return [
            'status' => StatusPesanan::class,
            'event_date' => 'date',
            'hold_expires_at' => 'datetime',
            'confirmed_at' => 'datetime',
            'session_done_at' => 'datetime',
            'accepted_at' => 'datetime',
            'portfolio_allowed' => 'boolean',
            'commission_rate' => 'integer',
            'commission_amount' => 'integer',
            'photographer_net' => 'integer',
        ];
    }

    /** Pesanan yang menahan jam fotografer: aktif, atau menunggu bayar yang masa tahannya belum habis. */
    public function scopeMemakaiJadwal(Builder $q): void
    {
        $q->whereIn('status', self::MEMAKAI_JADWAL)
            ->where(fn (Builder $w) => $w->where('status', '!=', 'menunggu_pembayaran')->orWhere('hold_expires_at', '>', now()));
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function photographer(): BelongsTo
    {
        return $this->belongsTo(Photographer::class);
    }

    public function photoType(): BelongsTo
    {
        return $this->belongsTo(PhotoType::class);
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    public function package(): BelongsTo
    {
        return $this->belongsTo(Package::class);
    }

    public function events(): HasMany
    {
        return $this->hasMany(OrderEvent::class)->orderBy('id');
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class, 'payable_id')->where('payable_type', 'order');
    }

    public function voucher(): BelongsTo
    {
        return $this->belongsTo(Voucher::class);
    }

    /** Pembayaran terakhir (yang sedang dipakai untuk membayar). */
    public function pembayaranTerakhir(): ?Payment
    {
        return $this->payments()->latest('id')->first();
    }

    public function review(): HasOne
    {
        return $this->hasOne(Review::class);
    }
}
