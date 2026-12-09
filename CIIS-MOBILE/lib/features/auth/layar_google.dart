import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/flavor.dart';
import '../../app/tema.dart';
import '../../core/galat.dart';
import '../../ui/komponen.dart';
import 'layar_otp.dart';
import 'repo_auth.dart';
import 'sesi.dart';

/// Lanjutkan dengan Google (ALUR 2.2): akun yang sudah tersambung langsung masuk; akun baru
/// melengkapi nomor HP (C012). Pengguna yang membatalkan pemilih akun tidak melihat pesan apa pun.
Future<void> lanjutkanDenganGoogle(BuildContext context, WidgetRef ref) async {
  try {
    final hasil = await ref.read(repoAuthProvider).masukGoogle();
    if (!context.mounted || hasil == null) return;
    switch (hasil) {
      case GoogleMasuk(:final pengguna):
        ref.read(sesiProvider.notifier).masuk(pengguna);
        if (pengguna.profilLengkap && KonfigurasiFlavor.aktif.flavor == Flavor.ciis) kembaliSetelahMasuk(context);
      case GooglePerluNomor():
        ref.read(tiketGoogleProvider.notifier).pasang(hasil);
        context.push('/masuk/google', extra: hasil);
    }
  } on GalatApi catch (g) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(g.pesan)));
  }
}

class TombolGoogle extends ConsumerStatefulWidget {
  const TombolGoogle({super.key, this.label = 'Lanjutkan dengan Google', this.kuning = false});
  final String label;
  final bool kuning;
  @override
  ConsumerState<TombolGoogle> createState() => _TombolGoogleState();
}

class _TombolGoogleState extends ConsumerState<TombolGoogle> {
  bool _memproses = false;

  Future<void> _tekan() async {
    setState(() => _memproses = true);
    await lanjutkanDenganGoogle(context, ref);
    if (mounted) setState(() => _memproses = false);
  }

  @override
  Widget build(BuildContext context) {
    final isi = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_memproses)
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
        else
          Image.asset('assets/gambar/google-g.png', width: 18, height: 18),
        const SizedBox(width: 10),
        Text(widget.label),
      ],
    );
    final gaya = ButtonStyle(minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)));
    return widget.kuning
        ? FilledButton(style: gaya, onPressed: _memproses ? null : _tekan, child: isi)
        : OutlinedButton(style: gaya, onPressed: _memproses ? null : _tekan, child: isi);
  }
}

/// C012 Lengkapi akun: akun Google baru wajib menambah nomor HP, lalu verifikasi kode OTP.
class LayarLengkapiNomorGoogle extends ConsumerStatefulWidget {
  const LayarLengkapiNomorGoogle({super.key, required this.google});
  final GooglePerluNomor google;
  @override
  ConsumerState<LayarLengkapiNomorGoogle> createState() => _LayarLengkapiNomorGoogleState();
}

class _LayarLengkapiNomorGoogleState extends ConsumerState<LayarLengkapiNomorGoogle> {
  final _nomor = TextEditingController();
  String? _salah;
  bool _memproses = false;

  String get _angka => _nomor.text.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^(62|0)'), '');
  bool get _valid => RegExp(r'^8\d{8,11}$').hasMatch(_angka);

  @override
  void initState() {
    super.initState();
    _nomor.addListener(() => setState(() => _salah = null));
  }

  @override
  void dispose() {
    _nomor.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!_valid) return setState(() => _salah = 'Nomor HP belum lengkap, minimal 10 angka');
    setState(() => _memproses = true);
    final nomor = '+62$_angka';
    // Tiket dipasang ulang: bisa saja dihapus kalau pengguna sempat kembali ke halaman Masuk.
    ref.read(tiketGoogleProvider.notifier).pasang(widget.google);
    try {
      final info = await ref.read(repoAuthProvider).mintaKode(nomor);
      if (mounted) context.push('/masuk/kode', extra: (nomor: nomor, info: info));
    } on GalatApi catch (g) {
      if (!mounted) return;
      if (g.kode == 'akun_dikunci' || g.kode == 'batas_kirim_kode') {
        context.push('/masuk/tunggu', extra: g);
      } else if (g.kode == 'tunggu_kirim_ulang') {
        context.push('/masuk/kode', extra: (nomor: nomor, info: null));
      } else {
        setState(() => _salah = g.kolom('phone') ?? g.pesan);
      }
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teks = Theme.of(context).textTheme;
    final g = widget.google;
    return Scaffold(
      appBar: AppBar(title: const Text('Lengkapi akun')),
      bottomNavigationBar: BilahBawah(child: TombolUtama(label: 'Kirim kode', memproses: _memproses, onPressed: _kirim)),
      body: ListView(
        padding: const EdgeInsets.all(CiisJarak.tepiLayar),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CiisWarna.permukaanHalus,
              borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: CiisWarna.latar, shape: BoxShape.circle),
                  child: Image.asset('assets/gambar/google-g.png', width: 16, height: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (g.nama != null) Text(g.nama!, style: teks.titleSmall, overflow: TextOverflow.ellipsis),
                      if (g.email != null)
                        Text(g.email!, style: teks.bodySmall?.copyWith(color: CiisWarna.teksKedua), overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: CiisJarak.md),
          Text('Untuk dihubungi fotografer saat sesi.', style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua)),
          const SizedBox(height: CiisJarak.md),
          Text('Nomor HP', style: teks.labelLarge),
          const SizedBox(height: CiisJarak.sm),
          TextField(
            controller: _nomor,
            autofocus: true,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(14)],
            style: teks.bodyLarge?.copyWith(fontWeight: FontWeight.w600, fontVariations: tebal(FontWeight.w600)),
            decoration: InputDecoration(
              hintText: '812 3456 7890',
              errorText: _salah,
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: CiisJarak.md, right: CiisJarak.sm),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('+62', style: teks.bodyLarge?.copyWith(fontWeight: FontWeight.w700, fontVariations: tebal(FontWeight.w700))),
                    const SizedBox(width: 8),
                    Container(width: 1, height: 22, color: CiisWarna.garis),
                  ],
                ),
              ),
            ),
            onSubmitted: (_) => _kirim(),
          ),
        ],
      ),
    );
  }
}

/// C128: akun Google ini sudah terhubung ke akun Ciis lain. Masuk saja dengan akun itu.
class LayarGoogleTerpakai extends ConsumerWidget {
  const LayarGoogleTerpakai({super.key, this.email});
  final String? email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teks = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Buat akun')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TombolGoogle(label: 'Masuk dengan Google', kuning: true),
              const SizedBox(height: CiisJarak.sm),
              TautanTeks('Pakai akun lain', onPressed: () => context.go('/masuk')),
            ],
          ),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(CiisJarak.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: CiisWarna.permukaanHalus, shape: BoxShape.circle),
                child: Image.asset('assets/gambar/google-g.png', width: 26, height: 26),
              ),
              const SizedBox(height: CiisJarak.md),
              Text('Akun Google sudah dipakai', style: teks.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: CiisJarak.sm),
              Text.rich(
                TextSpan(
                  style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua),
                  children: [
                    if (email != null) TextSpan(text: email, style: const TextStyle(color: CiisWarna.teksUtama, fontWeight: FontWeight.w800)),
                    TextSpan(text: email == null ? 'Akun Google ini sudah terhubung ke akun Ciis lain.' : ' sudah terhubung ke akun Ciis lain.'),
                    const TextSpan(text: ' Masuk saja dengan akun itu.'),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
