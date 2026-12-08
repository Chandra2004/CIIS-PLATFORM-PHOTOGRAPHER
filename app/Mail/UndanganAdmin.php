<?php

namespace App\Mail;

use App\Models\Admin;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

/** Email Undangan admin (ALUR 5.6): link berlaku 48 jam. Template Blade sesuai RULES 10.1. */
class UndanganAdmin extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public Admin $admin, public string $link, public string $pengundang) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'Undangan menjadi admin Ciis');
    }

    public function content(): Content
    {
        return new Content(view: 'emails.undangan-admin');
    }
}
