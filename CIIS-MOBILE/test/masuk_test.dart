import 'package:ciis_app/app/aplikasi.dart';
import 'package:ciis_app/app/flavor.dart';
import 'package:ciis_app/app/tema.dart';
import 'package:ciis_app/core/penyimpanan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Penyimpanan palsu tanpa plugin Android: belum ada token = tamu.
class PenyimpananUji extends Penyimpanan {
  PenyimpananUji({this.sudahKenal = true}) : super(const FlutterSecureStorage());
  final bool sudahKenal;
  final _tanda = <String>{};
  @override
  Future<bool> tanda(String kunci) async => kunci == 'pengenalan' ? (sudahKenal || _tanda.contains(kunci)) : _tanda.contains(kunci);
  @override
  Future<void> pasangTanda(String kunci) async => _tanda.add(kunci);
  @override
  Future<String?> token() async => null;
  @override
  Future<String> sidikPerangkat() async => 'uji';
}

void main() {
  // Ciis bisa dipakai melihat-lihat tanpa akun (ALUR 2.1 langkah 3): tamu langsung ke Beranda.
  testWidgets('Ciis tanpa token membuka Beranda dengan tombol Masuk', (tester) async {
    KonfigurasiFlavor.aktif = const KonfigurasiFlavor(flavor: Flavor.ciis, namaAplikasi: 'Ciis', alamatApi: 'http://localhost');
    await tester.pumpWidget(
      ProviderScope(overrides: [penyimpananProvider.overrideWithValue(PenyimpananUji())], child: const AplikasiCiis()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ada momen spesial?'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Masuk'), findsOneWidget);
    expect(Theme.of(tester.element(find.text('Masuk').first)).colorScheme.primary, CiisWarna.kuning);
  });

  for (final (flavor, nama, judul, warnaTombol) in [
    (Flavor.mitra, 'Ciis Mitra', 'Masuk sebagai fotografer', CiisWarna.tinta),
  ]) {
    testWidgets('$nama tanpa token diarahkan ke layar Daftar', (tester) async {
      KonfigurasiFlavor.aktif = KonfigurasiFlavor(flavor: flavor, namaAplikasi: nama, alamatApi: 'http://localhost');
      await tester.pumpWidget(
        ProviderScope(overrides: [penyimpananProvider.overrideWithValue(PenyimpananUji())], child: const AplikasiCiis()),
      );
      await tester.pumpAndSettle();

      expect(find.text(judul), findsOneWidget);
      expect(find.text('Lewati'), flavor == Flavor.ciis ? findsOneWidget : findsNothing);
      final tema = Theme.of(tester.element(find.text(judul)));
      expect(tema.colorScheme.primary, warnaTombol);
    });
  }

  testWidgets('nomor HP pendek ditolak dengan kalimat yang jelas', (tester) async {
    KonfigurasiFlavor.aktif = const KonfigurasiFlavor(flavor: Flavor.ciis, namaAplikasi: 'Ciis', alamatApi: 'http://localhost');
    await tester.pumpWidget(
      ProviderScope(overrides: [penyimpananProvider.overrideWithValue(PenyimpananUji())], child: const AplikasiCiis()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk atau daftar'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '812');
    await tester.tap(find.text('Lanjut'));
    await tester.pump();
    expect(find.text('Nomor HP belum lengkap, minimal 10 angka'), findsOneWidget);
  });

  testWidgets('pembukaan pertama menampilkan 3 layar pengenalan, Mulai membuka Beranda tanpa akun', (tester) async {
    KonfigurasiFlavor.aktif = const KonfigurasiFlavor(flavor: Flavor.ciis, namaAplikasi: 'Ciis', alamatApi: 'http://localhost');
    await tester.pumpWidget(
      ProviderScope(overrides: [penyimpananProvider.overrideWithValue(PenyimpananUji(sudahKenal: false))], child: const AplikasiCiis()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tinggal bilang ciis.'), findsOneWidget);

    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Uangmu aman sampai foto diterima.'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.text('Ada momen spesial?'), findsOneWidget);
  });
}
