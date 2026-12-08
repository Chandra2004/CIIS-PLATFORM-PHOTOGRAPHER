<!doctype html>
<html lang="id">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Selesaikan pembayaranmu</title></head>
<body style="margin:0;background:#F6F6F4;font-family:Arial,Helvetica,sans-serif;color:#17171C">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="padding:32px 16px">
    <tr><td align="center">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:480px;background:#FFFFFF;border-radius:16px;padding:32px">
            <tr><td style="font-size:20px;font-weight:900">ciis</td></tr>
            <tr><td style="padding-top:24px;font-size:22px;font-weight:900">Selesaikan pembayaranmu</td></tr>
            <tr><td style="padding-top:8px;font-size:15px;line-height:1.5;color:#6E6E78">
                Sisa 5 menit untuk <b style="color:#17171C">{{ $pesanan->package_name }}</b> bersama {{ $pesanan->photographer?->display_name }},
                {{ $pesanan->event_date->translatedFormat('l, j F Y') }} pukul {{ str_replace(':', '.', substr($pesanan->start_time, 0, 5)) }}.
                Setelah itu jamnya dilepas untuk orang lain.
            </td></tr>
            @if ($link)
            <tr><td style="padding-top:24px">
                <a href="{{ $link }}" style="display:inline-block;background:#FFD43B;color:#17171C;text-decoration:none;font-weight:800;font-size:15px;padding:14px 24px;border-radius:999px">Bayar sekarang</a>
            </td></tr>
            @endif
            <tr><td style="padding-top:20px;font-size:13px;line-height:1.5;color:#6E6E78">
                Total Rp{{ number_format($pesanan->total, 0, ',', '.') }}. Uangmu ditahan Ciis sampai foto kamu terima.
            </td></tr>
        </table>
    </td></tr>
</table>
</body>
</html>
