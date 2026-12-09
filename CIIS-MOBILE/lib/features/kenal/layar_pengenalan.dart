import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/penyimpanan.dart';
import '../../ui/ikon.dart';
import '../cari/widget_cari.dart';

/// Layar pengenalan sudah pernah dilihat di HP ini? null selama masih dibaca dari penyimpanan.
final pengenalanProvider = NotifierProvider<PengenalanNotifier, bool?>(PengenalanNotifier.new);

class PengenalanNotifier extends Notifier<bool?> {
  @override
  bool? build() {
    Future.microtask(() async => state = await ref.read(penyimpananProvider).tanda('pengenalan'));
    return null;
  }

  Future<void> selesai() async {
    await ref.read(penyimpananProvider).pasangTanda('pengenalan');
    state = true;
  }
}

/// 3 layar pengenalan berfoto hitam-putih penuh layar, hanya di Ciis (ALUR 2.1, C003 sampai C005). Tampil sekali.
/// Ciis Mitra langsung ke halaman Masuk tanpa pengenalan (keputusan 6 Des 2026).
class LayarPengenalan extends ConsumerStatefulWidget {
  const LayarPengenalan({super.key});
  @override
  ConsumerState<LayarPengenalan> createState() => _LayarPengenalanState();
}

class _LayarPengenalanState extends ConsumerState<LayarPengenalan> {
  final _halaman = PageController();
  int _ke = 0;
  static const _isi = [
    ('Tinggal bilang ciis.', 'Pesan fotografer untuk acara apa saja.'),
    ('Yang tampil pasti masih kosong.', 'Pilih tanggal, lihat fotografer yang bisa datang.'),
    ('Uangmu aman sampai foto diterima.', 'Batal? Uang kembali sesuai aturan.'),
  ];

  @override
  void dispose() {
    _halaman.dispose();
    super.dispose();
  }

  Future<void> _selesai(String tujuan) async {
    await ref.read(pengenalanProvider.notifier).selesai();
    if (mounted) context.go(tujuan);
  }

  @override
  Widget build(BuildContext context) {
    final terakhir = _ke == 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: CiisWarna.tinta,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _halaman,
              itemCount: 3,
              onPageChanged: (i) => setState(() => _ke = i),
              itemBuilder: (_, i) => ColorFiltered(
                // Foto hitam-putih sesuai desain pengenalan.
                colorFilter: const ColorFilter.matrix([
                  0.2126, 0.7152, 0.0722, 0, 0, //
                  0.2126, 0.7152, 0.0722, 0, 0,
                  0.2126, 0.7152, 0.0722, 0, 0,
                  0, 0, 0, 1, 0,
                ]),
                child: Image.asset('assets/gambar/kenal-${i + 1}.jpg', fit: BoxFit.cover),
              ),
            ),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.14, 0.4, 1],
                    colors: [Color(0x8017171C), Color(0x0017171C), Color(0x0017171C), Color(0xF217171C)],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, CiisJarak.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset('assets/gambar/ciis-ikon.png', width: 40, height: 40),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(_isi[_ke].$1, style: gayaJudul(34).copyWith(color: CiisWarna.diAtasTinta, height: 1.08)),
                    const SizedBox(height: 8),
                    Text(_isi[_ke].$2, style: gaya(16, FontWeight.w600, warna: const Color(0xD9FFFFFF))),
                    const SizedBox(height: 24),
                    if (!terakhir)
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => _halaman.animateToPage(2, duration: CiisGerak.halaman, curve: CiisGerak.kurvaPindah),
                            child: Text('Lewati', style: gaya(15, FontWeight.w700, warna: CiisWarna.diAtasTinta)),
                          ),
                          const Spacer(),
                          _Titik(_ke),
                          const Spacer(),
                          IconButton.filled(
                            onPressed: () => _halaman.nextPage(duration: CiisGerak.halaman, curve: CiisGerak.kurvaPindah),
                            style: IconButton.styleFrom(
                              backgroundColor: CiisWarna.kuning,
                              foregroundColor: CiisWarna.tinta,
                              fixedSize: const Size(56, 56),
                            ),
                            icon: const Icon(Ikon.caretKanan, size: 22),
                            tooltip: 'Lanjut',
                          ),
                        ],
                      )
                    else ...[
                      Center(child: _Titik(_ke)),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => _selesai('/beranda'),
                        style: FilledButton.styleFrom(backgroundColor: CiisWarna.kuning, foregroundColor: CiisWarna.tinta),
                        child: const Text('Mulai'),
                      ),
                      Center(
                        child: TextButton(
                          onPressed: () => _selesai('/masuk'),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Sudah punya akun? ',
                                  style: gaya(14, FontWeight.w600, warna: const Color(0xD9FFFFFF)),
                                ),
                                TextSpan(
                                  text: 'Masuk',
                                  style: gaya(
                                    14,
                                    FontWeight.w800,
                                    warna: CiisWarna.diAtasTinta,
                                  ).copyWith(decoration: TextDecoration.underline),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Titik extends StatelessWidget {
  const _Titik(this.ke);
  final int ke;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 3; i++)
        AnimatedContainer(
          duration: CiisGerak.pudar,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: i == ke ? 22 : 6,
          height: 6,
          decoration: BoxDecoration(color: i == ke ? CiisWarna.kuning : const Color(0x99FFFFFF), borderRadius: BorderRadius.circular(3)),
        ),
    ],
  );
}
