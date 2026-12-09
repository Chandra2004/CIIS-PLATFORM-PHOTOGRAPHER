<?php

namespace App\Mail;

use App\Models\Order;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

/** Email "Selesaikan pembayaranmu" 5 menit sebelum batas bayar (ALUR 3.7), berisi petunjuk bayar yang sama dengan aplikasi. */
class PengingatBayar extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public Order $pesanan, public ?string $metode, public ?array $petunjuk) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'Selesaikan pembayaranmu');
    }

    public function content(): Content
    {
        return new Content(view: 'emails.pengingat-bayar');
    }
}
