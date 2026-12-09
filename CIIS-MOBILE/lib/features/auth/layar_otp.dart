import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/ikon.dart';

import '../../app/flavor.dart';
import '../../app/tema.dart';
import '../../core/galat.dart';
import '../../ui/komponen.dart';
import '../../ui/kotak_otp.dart';
import 'repo_auth.dart';
import 'sesi.dart';

/// Isi kode OTP 6 digit (ALUR 2.2 langkah 2, layar C010, C011, C127).
/// Kode yang lengkap langsung diverifikasi tanpa harus menekan tombol.
class LayarOtp extends ConsumerStatefulWidget {
  const LayarOtp({super.key, required this.nomor, this.info});
  final String nomor;
  final InfoKode? info;

  @override
  ConsumerState<LayarOtp> createState() => _LayarOtpState();
}

class _LayarOtpState extends ConsumerState<LayarOtp> {
  final _kode = TextEditingController();
  Timer? _detak;
  InfoKode? _info;
  String _saluran = 'whatsapp';
  String? _salah;
  bool _kedaluwarsa = false;
  bool _memproses = false;

  @override
  void initState() {
    super.initState();
    _info = widget.info;
    _saluran = widget.info?.saluran ?? 'whatsapp';
    _detak = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _detak?.cancel();
    _kode.dispose();
    super.dispose();
  }

  int get _sisaKirimUlang => _info == null ? 0 : _info!.kirimUlangSetelah.difference(DateTime.now()).inSeconds;

  String get _nomorTampil {
    final a = widget.nomor.substring(3);
    return '+62 ${a.substring(0, 3)} ${a.substring(3, 7)} ${a.substring(7)}';
  }

  Future<void> _verifikasi(String kode) async {
    if (_memproses || kode.length != 6) return;
    setState(() {
      _memproses = true;
      _salah = null;
    });
    try {
      final hasil = await ref.read(repoAuthProvider).verifikasi(widget.nomor, kode);
      ref.read(sesiProvider.notifier).masuk(hasil.pengguna);
      // Akun baru: router mengarahkan ke Lengkapi profil. Akun lama di Ciis: kembali ke halaman sebelum Masuk
      // (misalnya profil fotografer yang tadi mau dipesan). Ciis Mitra: router mengarahkan sesuai status pengajuan.
      if (mounted && hasil.pengguna.profilLengkap && KonfigurasiFlavor.aktif.flavor == Flavor.ciis) kembaliSetelahMasuk(context);
    } on GalatApi catch (g) {
      if (!mounted) return;
      _kode.clear();
      if (g.kode == 'akun_dikunci') {
        context.pushReplacement('/masuk/tunggu', extra: g);
      } else if (g.kode == 'google_sudah_terhubung') {
        context.pushReplacement('/masuk/google-terpakai', extra: ref.read(tiketGoogleProvider)?.email);
        ref.read(tiketGoogleProvider.notifier).pasang(null);
      } else if (g.kode == 'tiket_google_kedaluwarsa' || g.kode == 'google_lain_tersambung') {
        ref.read(tiketGoogleProvider.notifier).pasang(null);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(g.pesan)));
        context.go('/masuk');
      } else {
        setState(() {
          _salah = g.pesan;
          _kedaluwarsa = g.kode == 'kode_kedaluwarsa';
        });
      }
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  Future<void> _kirimUlang({String? saluran}) async {
    setState(() => _memproses = true);
    try {
      final info = await ref.read(repoAuthProvider).mintaKode(widget.nomor, saluran: saluran ?? _saluran);
      setState(() {
        _info = info;
        _saluran = info.saluran;
        _salah = null;
        _kedaluwarsa = false;
        _kode.clear();
      });
    } on GalatApi catch (g) {
      if (!mounted) return;
      if (g.kode == 'akun_dikunci' || g.kode == 'batas_kirim_kode') {
        context.pushReplacement('/masuk/tunggu', extra: g);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(g.pesan)));
      }
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teks = Theme.of(context).textTheme;
    final sisa = _sisaKirimUlang;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali', onPressed: () => context.pop()),
        title: const Text('Masukkan kode OTP'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
        children: [
          const SizedBox(height: CiisJarak.sm),
          Text.rich(
            TextSpan(
              style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua),
              children: [
                const TextSpan(text: 'Kode 6 digit dikirim lewat '),
                TextSpan(
                  text: _saluran == 'sms' ? 'SMS' : 'WhatsApp',
                  style: const TextStyle(color: CiisWarna.teksUtama, fontWeight: FontWeight.w800),
                ),
                const TextSpan(text: ' ke '),
                TextSpan(
                  text: _nomorTampil,
                  style: const TextStyle(color: CiisWarna.teksUtama, fontWeight: FontWeight.w800),
                ),
                const TextSpan(text: '.'),
              ],
            ),
          ),
          const SizedBox(height: CiisJarak.lg),
          KotakOtp(pengendali: _kode, salah: _salah != null && !_kedaluwarsa, aktif: !_memproses, saatLengkap: _verifikasi),
          const SizedBox(height: CiisJarak.md),
          if (_salah != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Ikon.peringatan, size: 16, color: CiisWarna.merah),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(_salah!, style: teks.bodySmall?.copyWith(color: CiisWarna.merah)),
                ),
              ],
            )
          else if (_memproses)
            Center(child: Text('Memeriksa kode...', style: teks.bodySmall))
          else if (sisa > 0)
            Center(
              child: Text.rich(
                TextSpan(
                  style: teks.bodySmall,
                  children: [
                    const TextSpan(text: 'Kirim ulang dalam '),
                    TextSpan(
                      text: formatMenitDetik(sisa),
                      style: const TextStyle(color: CiisWarna.teksUtama, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            )
          else
            Center(child: TautanTeks('Kirim ulang kode', onPressed: () => _kirimUlang())),
          if (!_kedaluwarsa)
            Center(
              child: TautanTeks(
                _saluran == 'sms' ? 'Kirim lewat WhatsApp' : 'Kirim lewat SMS',
                onPressed: sisa > 0 || _memproses ? null : () => _kirimUlang(saluran: _saluran == 'sms' ? 'whatsapp' : 'sms'),
              ),
            ),
          const SizedBox(height: CiisJarak.md),
          const KotakInfo('Jangan berikan kode ini ke siapa pun, termasuk yang mengaku dari Ciis.', ikon: Ikon.perisaiCentang),
        ],
      ),
      bottomNavigationBar: BilahBawah(
        child: _kedaluwarsa || (_salah != null && sisa <= 0)
            ? TombolUtama(label: 'Kirim kode baru', ikon: Ikon.putarUlang, memproses: _memproses, onPressed: () => _kirimUlang())
            : TombolUtama(
                label: 'Verifikasi',
                memproses: _memproses,
                onPressed: _kode.text.length == 6 ? () => _verifikasi(_kode.text) : null,
              ),
      ),
    );
  }
}

/// Kembali ke halaman sebelum Masuk: Beranda di bawah, halaman asal di atasnya. Tanpa halaman asal, ke Beranda.
void kembaliSetelahMasuk(BuildContext context) {
  final router = GoRouter.of(context);
  final tujuan = ruteSebelumMasuk;
  ruteSebelumMasuk = null;
  router.go('/beranda');
  if (tujuan != null && tujuan != '/beranda' && !tujuan.startsWith('/masuk')) router.push(tujuan);
}
