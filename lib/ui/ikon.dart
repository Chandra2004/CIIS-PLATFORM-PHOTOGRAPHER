import 'package:material_ui/material_ui.dart';

/// Ikon Phosphor (sama dengan desain FigCraft) langsung dari font-nya.
/// Paket phosphor_flutter 2.1.0 belum cocok dengan Flutter 3.50, jadi titik kode ditulis di sini.
/// Tambahkan ikon baru dari https://phosphoricons.com sesuai kebutuhan layar.
abstract final class Ikon {
  static const _reguler = 'Phosphor';
  static const _tebal = 'Phosphor-Bold';
  static const _penuh = 'Phosphor-Fill';

  static const info = IconData(0xe2ce, fontFamily: _reguler);
  static const perisaiCentang = IconData(0xe40c, fontFamily: _reguler);
  static const panahKiri = IconData(0xe058, fontFamily: _tebal);
  static const putarUlang = IconData(0xe036, fontFamily: _tebal);
  static const whatsapp = IconData(0xe5d0, fontFamily: _penuh);
  static const peringatan = IconData(0xe4e2, fontFamily: _penuh);
  static const gembok = IconData(0xe308, fontFamily: _penuh);
  static const jamMundur = IconData(0xed2c, fontFamily: _penuh);

  // Pencarian dan profil fotografer (Tahap 1c).
  static const rumah = IconData(0xe2c2, fontFamily: _reguler);
  static const rumahPenuh = IconData(0xe2c2, fontFamily: _penuh);
  static const struk = IconData(0xe3ec, fontFamily: _reguler);
  static const strukPenuh = IconData(0xe3ec, fontFamily: _penuh);
  static const obrolan = IconData(0xe168, fontFamily: _reguler);
  static const obrolanPenuh = IconData(0xe168, fontFamily: _penuh);
  static const orang = IconData(0xe4c2, fontFamily: _reguler);
  static const orangPenuh = IconData(0xe4c2, fontFamily: _penuh);
  static const cari = IconData(0xe30c, fontFamily: _reguler);
  static const cariTebal = IconData(0xe30c, fontFamily: _tebal);
  static const filter = IconData(0xe434, fontFamily: _reguler);
  static const lonceng = IconData(0xe0ce, fontFamily: _reguler);
  static const pin = IconData(0xe316, fontFamily: _reguler);
  static const pinPenuh = IconData(0xe316, fontFamily: _penuh);
  static const caretBawah = IconData(0xe136, fontFamily: _tebal);
  static const caretKiri = IconData(0xe138, fontFamily: _tebal);
  static const caretKanan = IconData(0xe13a, fontFamily: _tebal);
  static const hati = IconData(0xe2a8, fontFamily: _tebal);
  static const hatiPenuh = IconData(0xe2a8, fontFamily: _penuh);
  static const bintang = IconData(0xe46a, fontFamily: _penuh);
  static const lencana = IconData(0xe606, fontFamily: _penuh);
  static const arah = IconData(0xeade, fontFamily: _reguler);
  static const kilat = IconData(0xe2de, fontFamily: _penuh);
  static const kilatGaris = IconData(0xe2de, fontFamily: _reguler);
  static const medali = IconData(0xe320, fontFamily: _penuh);
  static const kamera = IconData(0xe10e, fontFamily: _reguler);
  static const apertur = IconData(0xe00a, fontFamily: _reguler);
  static const baterai = IconData(0xe0ba, fontFamily: _reguler);
  static const bagikan = IconData(0xe408, fontFamily: _tebal);
  static const kalender = IconData(0xe10a, fontFamily: _reguler);
  static const kalenderPenuh = IconData(0xe10a, fontFamily: _penuh);
  static const kalenderSilang = IconData(0xe10c, fontFamily: _penuh);
  static const silang = IconData(0xe4f6, fontFamily: _tebal);
  static const silangTipis = IconData(0xe4f6, fontFamily: _reguler);
  static const centang = IconData(0xe182, fontFamily: _tebal);
  static const riwayat = IconData(0xe1a0, fontFamily: _reguler);
  static const tanya = IconData(0xe16c, fontFamily: _tebal);
  static const peta = IconData(0xe31a, fontFamily: _tebal);
  static const bidik = IconData(0xe1d6, fontFamily: _reguler);
  static const daftar = IconData(0xe2f2, fontFamily: _tebal);
  static const toga = IconData(0xe62c, fontFamily: _reguler);
  static const keluarga = IconData(0xe68e, fontFamily: _reguler);
  static const konfeti = IconData(0xe81a, fontFamily: _reguler);
  static const paket = IconData(0xe390, fontFamily: _reguler);
  static const pesawat = IconData(0xe5d6, fontFamily: _reguler);
  static const centangLingkaran = IconData(0xe184, fontFamily: _penuh);
  static const foto = IconData(0xe836, fontFamily: _reguler);
  static const bendera = IconData(0xe244, fontFamily: _reguler);
  static const tanpaSinyal = IconData(0xe4f2, fontFamily: _reguler);
  static const semua = IconData(0xe464, fontFamily: _reguler);
  static const catatan = IconData(0xe348, fontFamily: _reguler);

  // Pesan dan bayar (Tahap 1d).
  static const tiket = IconData(0xe490, fontFamily: _penuh);
  static const setengah = IconData(0xe18c, fontFamily: _reguler);
  static const lingkaran = IconData(0xe18a, fontFamily: _reguler);
  static const jamPasir = IconData(0xe2b2, fontFamily: _reguler);
  static const kartuBayar = IconData(0xe1d2, fontFamily: _penuh);
  static const hitungMundur = IconData(0xed2c, fontFamily: _reguler);
  static const telapak = IconData(0xe57e, fontFamily: _penuh);
  static const pengaturWaktu = IconData(0xe492, fontFamily: _penuh);
  static const jam = IconData(0xe19a, fontFamily: _reguler);
  static const kotakCentang = IconData(0xe186, fontFamily: _reguler);
  static const kalenderTambah = IconData(0xe714, fontFamily: _reguler);
  static const pengeras = IconData(0xe44a, fontFamily: _penuh);
  static const dompet = IconData(0xe68a, fontFamily: _reguler);
  static const dompetPenuh = IconData(0xe68a, fontFamily: _penuh);
  static const kalenderTitik = IconData(0xe7b4, fontFamily: _reguler);
  static const kalenderTitikPenuh = IconData(0xe7b4, fontFamily: _penuh);
  static const obrolanTeks = IconData(0xe178, fontFamily: _penuh);
  static const obrolanTitik = IconData(0xe16c, fontFamily: _reguler);
  static const peringatanGaris = IconData(0xe4e0, fontFamily: _reguler);

  /// Ikon kategori dari kolom categories.icon (nama ikon Phosphor).
  static IconData kategori(String? nama) => switch (nama) {
    'graduation-cap' => toga,
    'heart' => IconData(0xe2a8, fontFamily: _reguler),
    'confetti' => konfeti,
    'users-three' => keluarga,
    'package' => paket,
    'airplane-tilt' => pesawat,
    _ => semua,
  };
}
