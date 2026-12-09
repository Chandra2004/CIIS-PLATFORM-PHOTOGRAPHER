import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/penyimpanan.dart';
import '../cari/widget_cari.dart';

class LangkahTur {
  const LangkahTur(this.kunci, this.judul, this.isi);
  final GlobalKey kunci;
  final String judul;
  final String isi;
}

/// Tur singkat 3 langkah, sekali per HP (ALUR 2.1 langkah 4): layar diredupkan kecuali bagian yang ditunjuk.
/// Mengembalikan false kalau layar ini sedang tertutup halaman lain, supaya pemanggil bisa mencoba lagi nanti.
Future<bool> tampilkanTurSekali(BuildContext context, WidgetRef ref, List<LangkahTur> langkah, {bool tombolHitam = false}) async {
  final simpan = ref.read(penyimpananProvider);
  if (await simpan.tanda('tur')) return true;
  if (!context.mounted) return true;
  final rute = ModalRoute.of(context);
  if (rute != null && !rute.isCurrent) return false;
  // Posisi bagian yang disorot baru benar setelah animasi masuk halaman ini dan animasi
  // kembali dari halaman di atasnya selesai.
  await _tunggu(rute?.animation, AnimationStatus.completed);
  await _tunggu(rute?.secondaryAnimation, AnimationStatus.dismissed);
  if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
  await simpan.pasangTanda('tur');
  if (!context.mounted) return true;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: CiisGerak.pudar,
    pageBuilder: (_, _, _) => _Tur(langkah: langkah, tombolHitam: tombolHitam),
    transitionBuilder: (_, a, _, anak) => FadeTransition(opacity: a, child: anak),
  );
  return true;
}

Future<void> _tunggu(Animation<double>? gerak, AnimationStatus akhir) async {
  if (gerak == null || gerak.status == akhir) return;
  final selesai = Completer<void>();
  void dengar(AnimationStatus s) {
    if (s == akhir && !selesai.isCompleted) selesai.complete();
  }
  gerak.addStatusListener(dengar);
  await selesai.future;
  gerak.removeStatusListener(dengar);
}

class _Tur extends StatefulWidget {
  const _Tur({required this.langkah, required this.tombolHitam});
  final List<LangkahTur> langkah;
  final bool tombolHitam;
  @override
  State<_Tur> createState() => _TurState();
}

class _TurState extends State<_Tur> {
  int _ke = 0;

  Rect? _kotak() {
    final kotak = widget.langkah[_ke].kunci.currentContext?.findRenderObject() as RenderBox?;
    if (kotak == null || !kotak.hasSize) return null;
    return (kotak.localToGlobal(Offset.zero) & kotak.size).inflate(6);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.langkah[_ke];
    final kotak = _kotak();
    final layar = MediaQuery.sizeOf(context);
    final diBawah = kotak == null || kotak.center.dy < layar.height / 2;
    final terakhir = _ke == widget.langkah.length - 1;
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _Redup(kotak))),
          Positioned(
            left: CiisJarak.tepiLayar,
            right: CiisJarak.tepiLayar,
            top: diBawah ? (kotak?.bottom ?? 120) + 14 : null,
            bottom: diBawah ? null : layar.height - kotak.top + 14,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              decoration: BoxDecoration(color: CiisWarna.latar, borderRadius: BorderRadius.circular(CiisSudut.kartu)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.judul, style: gaya(17, FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(l.isi, style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (var i = 0; i < widget.langkah.length; i++)
                        Container(
                          margin: const EdgeInsets.only(right: 4),
                          width: i == _ke ? 18 : 6,
                          height: 5,
                          decoration: BoxDecoration(
                            color: i == _ke ? CiisWarna.tinta : CiisWarna.garis,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text('Lewati', style: gaya(14, FontWeight.w700, warna: CiisWarna.teksKedua)),
                      ),
                      FilledButton(
                        onPressed: terakhir ? () => Navigator.pop(context) : () => setState(() => _ke++),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(90, 48),
                          backgroundColor: widget.tombolHitam ? CiisWarna.tinta : CiisWarna.kuning,
                          foregroundColor: widget.tombolHitam ? CiisWarna.diAtasTinta : CiisWarna.tinta,
                        ),
                        child: Text(terakhir ? 'Selesai' : 'Lanjut'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lapisan gelap dengan lubang bergaris kuning di bagian yang ditunjuk.
class _Redup extends CustomPainter {
  _Redup(this.kotak);
  final Rect? kotak;

  @override
  void paint(Canvas canvas, Size size) {
    final luar = Path()..addRect(Offset.zero & size);
    // Sorotan dibatasi di dalam layar, supaya bagian di tepi (tab paling kiri) tidak terpotong.
    final batas = Rect.fromLTWH(4, 4, size.width - 8, size.height - 8);
    final lubang = kotak == null ? null : RRect.fromRectAndRadius(kotak!.intersect(batas), const Radius.circular(CiisSudut.kartuKecil));
    final jalur = lubang == null ? luar : Path.combine(PathOperation.difference, luar, Path()..addRRect(lubang));
    canvas.drawPath(jalur, Paint()..color = const Color(0x9917171C));
    if (lubang != null) {
      canvas.drawRRect(
        lubang,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = CiisWarna.kuning,
      );
    }
  }

  @override
  bool shouldRepaint(_Redup lama) => lama.kotak != kotak;
}
