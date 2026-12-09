import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/ikon.dart';

import 'package:smart_auth/smart_auth.dart';

import '../../app/flavor.dart';
import '../../app/tema.dart';
import '../../core/galat.dart';
import '../../ui/komponen.dart';
import 'layar_google.dart';
import 'repo_auth.dart';

/// Masuk atau daftar dengan nomor HP, satu alur untuk nomor baru dan lama (ALUR 2.2, layar C007 dan M006).
class LayarDaftar extends ConsumerStatefulWidget {
  const LayarDaftar({super.key});

  @override
  ConsumerState<LayarDaftar> createState() => _LayarDaftarState();
}

class _LayarDaftarState extends ConsumerState<LayarDaftar> {
  final _nomor = TextEditingController();
  final _fokus = FocusNode();
  String? _salah;
  bool _memproses = false;
  bool _sudahTawarkanSim = false;

  bool get _mitra => KonfigurasiFlavor.aktif.flavor == Flavor.mitra;

  /// Angka setelah +62, tanpa 0 di depan. Valid kalau 9 sampai 12 angka diawali 8 (10 sampai 13 angka dengan 0).
  String get _angka => _nomor.text.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^(62|0)'), '');
  bool get _valid => RegExp(r'^8\d{8,11}$').hasMatch(_angka);

  @override
  void initState() {
    super.initState();
    _nomor.addListener(() => setState(() => _salah = null));
    _fokus.addListener(_tawarkanNomorSim);
  }

  @override
  void dispose() {
    _nomor.dispose();
    _fokus.dispose();
    super.dispose();
  }

  /// Android menawarkan nomor dari kartu SIM (Phone Number Hint) saat kolom pertama kali disentuh.
  Future<void> _tawarkanNomorSim() async {
    if (!_fokus.hasFocus || _sudahTawarkanSim || _nomor.text.isNotEmpty) return;
    _sudahTawarkanSim = true;
    final hasil = await SmartAuth.instance.requestPhoneNumberHint();
    if (hasil.hasData && mounted) {
      final angka = hasil.requireData.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^(62|0)'), '');
      _nomor.text = angka;
    }
  }

  Future<void> _lanjut({String saluran = 'whatsapp'}) async {
    if (!_valid) {
      setState(() => _salah = 'Nomor HP belum lengkap, minimal 10 angka');
      return;
    }
    setState(() => _memproses = true);
    // Masuk biasa dengan nomor HP: tiket Google yang tertinggal tidak ikut terkirim.
    ref.read(tiketGoogleProvider.notifier).pasang(null);
    final nomor = '+62$_angka';
    try {
      final info = await ref.read(repoAuthProvider).mintaKode(nomor, saluran: saluran);
      if (mounted) context.push('/masuk/kode', extra: (nomor: nomor, info: info));
    } on GalatApi catch (g) {
      if (!mounted) return;
      if (g.kode == 'akun_dikunci' || g.kode == 'batas_kirim_kode') {
        context.push('/masuk/tunggu', extra: g);
      } else if (g.kode == 'tunggu_kirim_ulang') {
        // Kode sebelumnya masih berlaku: langsung ke layar isi kode.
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
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
          children: [
            const SizedBox(height: CiisJarak.sm),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(_mitra ? 'assets/gambar/ciis-mitra-ikon.png' : 'assets/gambar/ciis-ikon.png', width: 40, height: 40),
                ),
                const Spacer(),
                // Tamu Ciis boleh melihat-lihat tanpa akun. Ciis Mitra wajib masuk.
                if (!_mitra) TextButton(onPressed: () => context.go('/beranda'), child: const Text('Lewati')),
              ],
            ),
            const SizedBox(height: CiisJarak.xl),
            Text(_mitra ? 'Masuk sebagai fotografer' : 'Masuk atau daftar', style: teks.headlineMedium),
            const SizedBox(height: CiisJarak.sm),
            Text('Pakai nomor HP. Tanpa password.', style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua)),
            const SizedBox(height: CiisJarak.lg),
            Text('Nomor HP', style: teks.labelLarge),
            const SizedBox(height: CiisJarak.sm),
            TextField(
              controller: _nomor,
              focusNode: _fokus,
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
                      Text(
                        '+62',
                        style: teks.bodyLarge?.copyWith(fontWeight: FontWeight.w700, fontVariations: tebal(FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      Container(width: 1, height: 22, color: CiisWarna.garis),
                    ],
                  ),
                ),
              ),
              onSubmitted: (_) => _lanjut(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Ikon.whatsapp, size: 16, color: CiisWarna.hijau),
                const SizedBox(width: 8),
                Text('Kode OTP dikirim lewat WhatsApp', style: teks.bodySmall),
              ],
            ),
            const SizedBox(height: CiisJarak.lg),
            TombolUtama(label: 'Lanjut', memproses: _memproses, onPressed: _lanjut),
            const SizedBox(height: CiisJarak.sm),
            Center(
              child: TautanTeks('Kirim lewat SMS', onPressed: _memproses ? null : () => _lanjut(saluran: 'sms')),
            ),
            const SizedBox(height: CiisJarak.md),
            Row(
              children: [
                const Expanded(child: Divider(color: CiisWarna.garis)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('atau', style: teks.bodySmall?.copyWith(color: CiisWarna.teksKedua)),
                ),
                const Expanded(child: Divider(color: CiisWarna.garis)),
              ],
            ),
            const SizedBox(height: CiisJarak.md),
            const TombolGoogle(),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.md),
          child: Text.rich(
            TextSpan(
              style: teks.bodySmall,
              children: [
                const TextSpan(text: 'Dengan lanjut, kamu setuju dengan '),
                TextSpan(
                  text: _mitra ? 'Syarat Mitra Fotografer' : 'Syarat dan Ketentuan',
                  style: const TextStyle(color: CiisWarna.teksUtama, fontWeight: FontWeight.w800),
                ),
                const TextSpan(text: ' serta '),
                TextSpan(
                  text: 'Kebijakan Privasi',
                  style: const TextStyle(color: CiisWarna.teksUtama, fontWeight: FontWeight.w800),
                ),
                const TextSpan(text: ' Ciis.'),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
