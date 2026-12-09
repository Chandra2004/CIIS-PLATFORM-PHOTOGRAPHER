<?php

namespace App\Http\Resources;

use App\Enums\StatusPesanan as S;
use App\Models\Order;
use App\Models\Payment;
use App\Services\LayananCari;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Pesanan untuk aplikasi Ciis (pelanggan) dan Ciis Mitra (fotografer, dengan ?untuk=mitra lewat untukMitra()). */
class PesananResource extends JsonResource
{
    private bool $mitra = false;

    public function untukMitra(): static
    {
        $this->mitra = true;

        return $this;
    }

    /** Status bayar, ditambah petunjuk bayar (QR, nomor VA) untuk pelanggan selama masih menunggu. */
    public static function bayar(Payment $b, bool $mitra = false): array
    {
        $petunjuk = ! $mitra && $b->status === 'pending' ? ($b->raw['petunjuk'] ?? null) : null;

        return [
            'status' => $b->status,
            'method' => $b->method,
            'paid_at' => $b->paid_at?->toIso8601String(),
            'amount' => (int) $b->amount,
            'instructions' => $petunjuk ? array_diff_key($petunjuk, ['transaction_id' => 1]) : null,
        ];
    }

    public function toArray(Request $request): array
    {
        /** @var Order $o */
        $o = $this->resource;
        $o->loadMissing('photographer.albums.photos', 'category', 'customer', 'voucher', 'events');
        $bayar = $o->pembayaranTerakhir();
        $p = $o->photographer;

        return [
            'code' => $o->code,
            'status' => $o->status->value,
            'status_label' => $o->status->label(),
            'photographer' => [
                'id' => $p->id, 'slug' => $p->slug, 'name' => $p->display_name,
                'short_name' => app(LayananCari::class)->namaPendek($p->display_name),
                'cover_url' => app(LayananCari::class)->sampul($p), 'booking_mode' => $p->booking_mode,
            ],
            'customer' => $this->mitra ? [
                'name' => $o->customer->name,
                'since' => $o->customer->created_at?->toDateString(),
                'orders_count' => Order::where('customer_id', $o->customer_id)->where('photographer_id', $p->id)->whereIn('status', Order::MEMAKAI_JADWAL)->count(),
            ] : null,
            'category' => $o->category?->name,
            'package' => ['id' => $o->package_id, 'name' => $o->package_name, 'note' => $o->package_note, 'price' => (int) $o->package_price],
            'event_date' => $o->event_date->toDateString(),
            'start_time' => substr($o->start_time, 0, 5),
            'end_time' => substr($o->end_time, 0, 5),
            'duration_hours' => (int) $o->duration_hours,
            'location_text' => $o->location_text,
            'lat' => (float) $o->lat,
            'lng' => (float) $o->lng,
            'note' => $o->note,
            'portfolio_allowed' => (bool) $o->portfolio_allowed,
            'discount' => (int) $o->discount,
            'voucher_code' => $o->voucher?->code,
            'total' => (int) $o->total,
            // Pendapatan fotografer = yang dibayar pelanggan dikurangi komisi Ciis, sebelum biaya pembayaran.
            'commission' => $this->mitra ? ['rate' => (int) $o->commission_rate, 'amount' => (int) $o->commission_amount] : null,
            'earnings' => $this->mitra ? (int) $o->photographer_net : null,
            'edit_quota' => (int) $o->edit_quota,
            'pay_before' => $o->status === S::MenungguPembayaran ? $o->hold_expires_at?->toIso8601String() : null,
            'confirm_before' => $o->status === S::MenungguKonfirmasi ? $o->hold_expires_at?->toIso8601String() : null,
            'cancel_reason' => $o->cancel_reason,
            'payment' => $bayar ? self::bayar($bayar, $this->mitra) : null,
            'events' => $o->events->map(fn ($e) => ['status' => $e->status, 'actor' => $e->actor_type, 'at' => $e->created_at->toIso8601String()])->values(),
            'created_at' => $o->created_at->toIso8601String(),
        ];
    }
}
