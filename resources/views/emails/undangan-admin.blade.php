<!doctype html>
<html lang="id">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Undangan admin Ciis</title></head>
<body style="margin:0;background:#F6F6F4;font-family:Arial,Helvetica,sans-serif;color:#17171C">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="padding:32px 16px">
    <tr><td align="center">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:480px;background:#FFFFFF;border-radius:16px;padding:32px">
            <tr><td style="font-size:20px;font-weight:900">ciis <span style="font-size:11px;background:#F1F1EE;border-radius:6px;padding:2px 6px">admin</span></td></tr>
            <tr><td style="padding-top:24px;font-size:22px;font-weight:900">Kamu diundang</td></tr>
            <tr><td style="padding-top:8px;font-size:15px;line-height:1.5;color:#6E6E78">
                {{ $pengundang }} mengundangmu sebagai <b style="color:#17171C">{{ $admin->role->label }}</b> di panel Ciis.
            </td></tr>
            <tr><td style="padding-top:24px">
                <a href="{{ $link }}" style="display:inline-block;background:#17171C;color:#FFFFFF;text-decoration:none;font-weight:800;font-size:15px;padding:14px 24px;border-radius:999px">Terima undangan</a>
            </td></tr>
            <tr><td style="padding-top:20px;font-size:13px;line-height:1.5;color:#6E6E78">
                Link berlaku sampai {{ $admin->invite_expires_at->timezone('Asia/Jakarta')->translatedFormat('j F Y, H.i') }} WIB.
                Setelah membuat password, kamu wajib memasang Google Authenticator. Abaikan email ini kalau kamu tidak merasa diundang.
            </td></tr>
        </table>
    </td></tr>
</table>
</body>
</html>
