import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/ikon.dart';

import '../../app/tema.dart';
import '../../core/galat.dart';
import '../../ui/komponen.dart';

/// Akun dikunci (kode salah 5 kali) atau batas kirim kode tercapai, dengan hitung mundur (layar C015, C127).
class LayarTunggu extends StatefulWidget {
  const LayarTunggu({super.key, required this.galat});
  final GalatApi galat;

  @override
  State<LayarTunggu> createState() => _LayarTungguState();
}

class _LayarTungguState extends State<LayarTunggu> {
  late final DateTime _sampai = DateTime.now().add(Duration(seconds: widget.galat.tunggu ?? 900));
  Timer? _detak;

  bool get _dikunci => widget.galat.kode == 'akun_dikunci';

  @override
  void initState() {
    super.initState();
    _detak = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _detak?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teks = Theme.of(context).textTheme;
    final sisa = _sampai.difference(DateTime.now()).inSeconds;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: CiisJarak.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(color: CiisWarna.permukaanRedup, shape: BoxShape.circle),
                  child: Icon(_dikunci ? Ikon.gembok : Ikon.jamMundur, size: 32),
                ),
                const SizedBox(height: CiisJarak.lg),
                Text(_dikunci ? 'Terlalu banyak kode salah' : 'Tunggu sebentar', style: teks.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: CiisJarak.sm),
                Text(
                  _dikunci
                      ? 'Demi keamanan, coba lagi setelah waktu ini habis.'
                      : 'Kode sudah diminta 5 kali dalam 1 jam. Kamu bisa minta lagi setelah waktu ini habis.',
                  style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: CiisJarak.lg),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: CiisJarak.md, vertical: CiisJarak.sm),
                  decoration: BoxDecoration(color: CiisWarna.permukaanRedup, borderRadius: BorderRadius.circular(CiisSudut.penuh)),
                  child: Text(
                    formatMenitDetik(sisa),
                    style: teks.titleMedium?.copyWith(fontFamily: 'Geist', fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: BilahBawah(
        child: TombolUtama(label: sisa > 0 ? 'Kembali' : 'Coba lagi', onPressed: () => context.go('/masuk')),
      ),
    );
  }
}
