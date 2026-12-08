import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'flavor.dart';

/// Token warna dari DESIGN.md. Layar tidak boleh menulis kode warna langsung (RULES 9.2).
abstract final class CiisWarna {
  static const kuning = Color(0xFFFFD23F);
  static const kuningTua = Color(0xFFE5B91F);
  static const kuningMuda = Color(0xFFFFF4CC);
  static const tinta = Color(0xFF17171C);
  static const diAtasTinta = Color(0xFFFFFFFF);
  static const latar = Color(0xFFFFFFFF);
  static const halaman = Color(0xFFFAFAF7);
  static const permukaanHalus = Color(0xFFF6F6F4);
  static const permukaanRedup = Color(0xFFF3F3F1);
  static const skeleton = Color(0xFFECECE9);
  static const teksUtama = Color(0xFF17171C);
  static const teksKedua = Color(0xFF6E6E78);
  static const garis = Color(0xFFE7E7EA);
  static const hijau = Color(0xFF1F9D55);
  static const hijauMuda = Color(0xFFE6F4EC);
  static const merah = Color(0xFFD64545);
  static const merahMuda = Color(0xFFFBEAEA);
  static const nonaktif = Color(0xFFEDEDEA);
  static const scrim = Color(0x7317171C); // 45%
  static const snackbar = Color(0xFF313033);
}

/// Skala jarak 4 dp (DESIGN.md spacing).
abstract final class CiisJarak {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const tepiLayar = 16.0;
}

/// Sudut (DESIGN.md rounded).
abstract final class CiisSudut {
  static const fotoKecil = 12.0;
  static const isian = 14.0;
  static const kartuKecil = 20.0;
  static const kartu = 24.0;
  static const lembar = 28.0;
  static const dialog = 28.0;
  static const penuh = 9999.0;
}

/// Durasi dan kurva gerak (DESIGN.md motion).
abstract final class CiisGerak {
  static const pudar = Duration(milliseconds: 200);
  static const lembar = Duration(milliseconds: 300);
  static const halaman = Duration(milliseconds: 320);
  static const tekan = Duration(milliseconds: 160);
  static const kurva = Curves.easeOutCubic;
  static const kurvaPindah = Curves.easeInOutCubic;
  static const skalaTekan = 0.97;
}

const _judul = 'Inter';

/// Font Ciis berupa font variabel, jadi ketebalan dikirim lewat sumbu 'wght'.
List<FontVariation> tebal(FontWeight berat) => [FontVariation.weight(berat.value.toDouble())];
const _teks = 'Inter';
const _angka = 'Geist';

TextTheme _teksTema() {
  TextStyle j(double ukuran, double tinggi, {double spasi = 0}) => TextStyle(
    fontFamily: _judul,
    fontSize: ukuran,
    fontWeight: FontWeight.w700,
    fontVariations: tebal(FontWeight.w700),
    height: tinggi,
    letterSpacing: spasi,
    color: CiisWarna.teksUtama,
  );
  TextStyle t(double ukuran, FontWeight berat, double tinggi, [Color warna = CiisWarna.teksUtama]) =>
      TextStyle(fontFamily: _teks, fontSize: ukuran, fontWeight: berat, fontVariations: tebal(berat), height: tinggi, color: warna);
  return TextTheme(
    displayLarge: j(36, 1.08, spasi: -0.54),
    headlineMedium: j(28, 1.15),
    titleLarge: j(24, 1.2),
    titleMedium: j(18, 1.25),
    bodyLarge: t(16, FontWeight.w500, 1.6),
    bodyMedium: t(15, FontWeight.w500, 1.5),
    labelLarge: t(13, FontWeight.w700, 1.3),
    bodySmall: t(12, FontWeight.w600, 1.3, CiisWarna.teksKedua),
  );
}

/// Angka besar (Rp, hitungan) memakai Geist dengan angka sama lebar.
final ciisAngkaBesar = TextStyle(
  fontFamily: _angka,
  fontSize: 32,
  fontWeight: FontWeight.w900,
  fontVariations: tebal(FontWeight.w900),
  height: 1.1,
  fontFeatures: const [FontFeature.tabularFigures()],
);

ThemeData temaCiis(Flavor flavor) {
  // Ciis: tombol utama kuning, teks hitam. Ciis Mitra: tombol utama hitam, teks putih (DESIGN.md components).
  final utama = flavor == Flavor.ciis ? CiisWarna.kuning : CiisWarna.tinta;
  final diAtasUtama = flavor == Flavor.ciis ? CiisWarna.tinta : CiisWarna.diAtasTinta;
  final skema = ColorScheme.fromSeed(seedColor: CiisWarna.kuning).copyWith(
    primary: utama,
    onPrimary: diAtasUtama,
    secondary: CiisWarna.kuningMuda,
    onSecondary: CiisWarna.tinta,
    surface: CiisWarna.latar,
    onSurface: CiisWarna.teksUtama,
    onSurfaceVariant: CiisWarna.teksKedua,
    outline: CiisWarna.garis,
    error: CiisWarna.merah,
    onError: CiisWarna.diAtasTinta,
  );
  final teks = _teksTema();
  final bentukPenuh = const StadiumBorder();
  return ThemeData(
    useMaterial3: true,
    colorScheme: skema,
    scaffoldBackgroundColor: CiisWarna.latar,
    fontFamily: _teks,
    textTheme: teks,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: CiisWarna.latar,
      foregroundColor: CiisWarna.teksUtama,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: teks.titleMedium,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: utama,
        foregroundColor: diAtasUtama,
        disabledBackgroundColor: CiisWarna.nonaktif,
        disabledForegroundColor: CiisWarna.teksKedua,
        minimumSize: const Size.fromHeight(56),
        shape: bentukPenuh,
        textStyle: TextStyle(fontFamily: _teks, fontSize: 16, fontWeight: FontWeight.w800, fontVariations: tebal(FontWeight.w800)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CiisWarna.teksUtama,
        minimumSize: const Size.fromHeight(56),
        shape: bentukPenuh,
        side: const BorderSide(color: CiisWarna.garis),
        textStyle: TextStyle(fontFamily: _teks, fontSize: 16, fontWeight: FontWeight.w800, fontVariations: tebal(FontWeight.w800)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: CiisWarna.teksUtama,
        textStyle: TextStyle(fontFamily: _teks, fontSize: 15, fontWeight: FontWeight.w800, fontVariations: tebal(FontWeight.w800)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CiisWarna.latar,
      contentPadding: const EdgeInsets.symmetric(horizontal: CiisJarak.md, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CiisSudut.isian),
        borderSide: const BorderSide(color: CiisWarna.garis),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CiisSudut.isian),
        borderSide: const BorderSide(color: CiisWarna.garis),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CiisSudut.isian),
        borderSide: const BorderSide(color: CiisWarna.tinta, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CiisSudut.isian),
        borderSide: const BorderSide(color: CiisWarna.merah, width: 2),
      ),
      hintStyle: TextStyle(color: CiisWarna.teksKedua, fontWeight: FontWeight.w500, fontVariations: tebal(FontWeight.w500)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: CiisWarna.latar,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(CiisSudut.lembar))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: CiisWarna.latar,
      titleTextStyle: teks.titleLarge,
      contentTextStyle: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(CiisSudut.dialog))),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: CiisWarna.snackbar,
      behavior: SnackBarBehavior.floating,
      actionTextColor: CiisWarna.kuning,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: CiisWarna.latar,
      indicatorColor: CiisWarna.kuningMuda,
      labelTextStyle: WidgetStatePropertyAll(teks.labelLarge),
    ),
    // Sakelar M3: nyala = trek tinta, bulatan putih bercentang; mati = trek bergaris, bulatan abu kecil (DESIGN.md Components).
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? CiisWarna.latar : CiisWarna.teksKedua),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? CiisWarna.tinta : CiisWarna.latar),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.transparent : CiisWarna.teksKedua,
      ),
    ),
    dividerTheme: const DividerThemeData(color: CiisWarna.garis, thickness: 1, space: 1),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: PredictiveBackPageTransitionsBuilder()}),
  );
}
