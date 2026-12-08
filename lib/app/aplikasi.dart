import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/sesi.dart';
import 'flavor.dart';
import 'router.dart';
import 'tema.dart';

/// Akar aplikasi untuk kedua flavor.
class AplikasiCiis extends ConsumerWidget {
  const AplikasiCiis({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final konfig = KonfigurasiFlavor.aktif;
    return MaterialApp.router(
      title: konfig.namaAplikasi,
      debugShowCheckedModeBanner: false,
      theme: temaCiis(konfig.flavor),
      routerConfig: ref.watch(routerProvider),
      // Bawaan ikon status bar gelap; layar berlatar gelap (pengenalan, pesanan masuk) memasang gaya terang sendiri.
      builder: (_, anak) => AnnotatedRegion<SystemUiOverlayStyle>(value: SystemUiOverlayStyle.dark, child: anak!),
    );
  }
}

/// Splash: Ciis berlatar kuning, Ciis Mitra berlatar hitam. Tampil selama status masuk diperiksa.
class LayarSplash extends ConsumerWidget {
  const LayarSplash({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mitra = KonfigurasiFlavor.aktif.flavor == Flavor.mitra;
    final sesi = ref.watch(sesiProvider);
    final warnaTeks = mitra ? CiisWarna.diAtasTinta : CiisWarna.tinta;
    return Scaffold(
      backgroundColor: mitra ? CiisWarna.tinta : CiisWarna.kuning,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(CiisSudut.kartu),
              child: Image.asset(mitra ? 'assets/gambar/ciis-mitra-ikon.png' : 'assets/gambar/ciis-ikon.png', width: 96, height: 96),
            ),
            const SizedBox(height: CiisJarak.md),
            Text(KonfigurasiFlavor.aktif.namaAplikasi, style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: warnaTeks)),
            if (sesi.status == StatusSesi.gagalMuat) ...[
              const SizedBox(height: CiisJarak.lg),
              Text(
                sesi.galat?.pesan ?? '',
                style: TextStyle(color: warnaTeks),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: CiisJarak.md),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: warnaTeks,
                  side: BorderSide(color: warnaTeks),
                  minimumSize: const Size(160, 48),
                ),
                onPressed: () => ref.read(sesiProvider.notifier).muat(),
                child: const Text('Coba lagi'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
