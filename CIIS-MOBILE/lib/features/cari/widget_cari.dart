import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/galat.dart';
import '../../ui/ikon.dart';
import '../auth/sesi.dart';
import 'model_cari.dart';
import 'repo_cari.dart';

TextStyle gaya(double ukuran, FontWeight berat, {Color warna = CiisWarna.teksUtama, double? tinggi}) =>
    TextStyle(fontFamily: 'Inter', fontSize: ukuran, fontWeight: berat, fontVariations: tebal(berat), color: warna, height: tinggi);

TextStyle gayaJudul(double ukuran) => TextStyle(
  fontFamily: 'Inter',
  fontSize: ukuran,
  fontWeight: FontWeight.w700,
  fontVariations: tebal(FontWeight.w700),
  height: 1.15,
  color: CiisWarna.teksUtama,
);

/// Foto dari server dengan kotak abu saat dimuat atau gagal.
class FotoJaringan extends StatelessWidget {
  const FotoJaringan(this.url, {super.key, this.radius = 0, this.fit = BoxFit.cover, this.lebar, this.tinggi});
  final String? url;
  final double radius;
  final BoxFit fit;
  final double? lebar;
  final double? tinggi;

  @override
  Widget build(BuildContext context) {
    final kosong = Container(width: lebar, height: tinggi, color: CiisWarna.skeleton);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null
          ? kosong
          : Image.network(
              urlGambar(url!),
              // Tanpa ukuran: isi penuh ruang dari induk (kartu, kotak grid, layar penuh).
              width: lebar ?? double.infinity,
              height: tinggi ?? double.infinity,
              fit: fit,
              cacheWidth: lebar == null ? 900 : (lebar! * 2.5).round(),
              frameBuilder: (_, anak, bingkai, sinkron) =>
                  sinkron ? anak : AnimatedOpacity(opacity: bingkai == null ? 0 : 1, duration: CiisGerak.pudar, child: anak),
              loadingBuilder: (_, anak, proses) => proses == null ? anak : Stack(fit: StackFit.passthrough, children: [kosong, anak]),
              errorBuilder: (_, _, _) => kosong,
            ),
    );
  }
}

/// Kotak abu untuk keadaan memuat (skeleton).
class Kerangka extends StatelessWidget {
  const Kerangka({super.key, this.lebar, this.tinggi = 14, this.radius = 8});
  final double? lebar;
  final double tinggi;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: lebar,
    height: tinggi,
    decoration: BoxDecoration(color: CiisWarna.skeleton, borderRadius: BorderRadius.circular(radius)),
  );
}

/// Denyut skeleton bersama (DESIGN.md Loading): opasitas 1,0 ke 0,55 selama 1200 ms, bolak-balik.
/// Satu animasi untuk satu layar kerangka, jadi semua balok berdenyut serempak. Diam kalau "Hapus animasi" aktif.
class Berdenyut extends StatefulWidget {
  const Berdenyut({super.key, required this.child});
  final Widget child;
  @override
  State<Berdenyut> createState() => _BerdenyutState();
}

class _BerdenyutState extends State<Berdenyut> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200), lowerBound: 0.55, upperBound: 1)
    ..value = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _a.stop();
      _a.value = 1;
    } else if (!_a.isAnimating) {
      _a.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _a, child: widget.child);
}

/// Kerangka daftar kartu (foto kecil, dua baris teks) untuk layar yang memuat daftar.
class KerangkaDaftar extends StatelessWidget {
  const KerangkaDaftar({
    super.key,
    this.jumlah = 4,
    this.padding = const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 0),
  });
  final int jumlah;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Berdenyut(
    child: Padding(
      padding: padding,
      child: Column(
        children: [
          for (var i = 0; i < jumlah; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  const Kerangka(lebar: 56, tinggi: 56, radius: CiisSudut.fotoKecil),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(widthFactor: i.isEven ? 0.7 : 0.55, child: const Kerangka(tinggi: 14)),
                        const SizedBox(height: 8),
                        const FractionallySizedBox(widthFactor: 0.4, child: Kerangka(tinggi: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

/// Chip bulat: terpilih berwarna kuning muda dengan garis kuning.
class ChipPil extends StatelessWidget {
  const ChipPil({super.key, required this.label, this.ikon, this.terpilih = false, this.onTap, this.ikonKanan, this.kecil = false});
  final String label;
  final IconData? ikon;
  final IconData? ikonKanan;
  final bool terpilih;
  final bool kecil;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: terpilih ? CiisWarna.kuningMuda : CiisWarna.latar,
    shape: StadiumBorder(side: BorderSide(color: terpilih ? CiisWarna.kuning : CiisWarna.garis)),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (ikon != null) ...[Icon(ikon, size: 18), const SizedBox(width: 8)],
            Text(label, style: gaya(kecil ? 13.5 : 14.5, FontWeight.w700)),
            if (ikonKanan != null) ...[const SizedBox(width: 8), Icon(ikonKanan, size: 14)],
          ],
        ),
      ),
    ),
  );
}

/// Label kecil di kartu: Berpengalaman (kuning) dan Instant booking (abu).
class LabelKecil extends StatelessWidget {
  const LabelKecil(this.label, this.ikon, {super.key, this.kuning = false});
  final String label;
  final IconData ikon;
  final bool kuning;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: kuning ? CiisWarna.kuningMuda : CiisWarna.permukaanHalus,
      borderRadius: BorderRadius.circular(CiisSudut.penuh),
      border: Border.all(color: kuning ? CiisWarna.kuningMuda : CiisWarna.garis),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 12),
        const SizedBox(width: 4),
        Text(label, style: gaya(11.5, FontWeight.w800)),
      ],
    ),
  );
}

/// Rating di atas foto kartu: bintang, angka, dan jumlah ulasan.
class LabelRating extends StatelessWidget {
  const LabelRating(this.k, {super.key});
  final KartuFotografer k;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: CiisWarna.latar.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(CiisSudut.penuh)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Ikon.bintang, size: 13, color: CiisWarna.kuningTua),
        const SizedBox(width: 4),
        Text(k.jumlahUlasan == 0 ? 'Baru' : angkaKoma(k.rating), style: gaya(12.5, FontWeight.w800)),
        if (k.jumlahUlasan > 0) Text(' (${k.jumlahUlasan})', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
      ],
    ),
  );
}

/// Tombol hati bulat putih. Tamu diarahkan ke halaman Masuk (butuh akun).
class TombolHati extends ConsumerWidget {
  const TombolHati(this.k, {super.key, this.ukuran = 36});
  final KartuFotografer k;
  final double ukuran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(favoritLokalProvider);
    final aktif = ref.read(favoritLokalProvider.notifier).nilai(k);
    return Material(
      color: CiisWarna.latar,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () async {
          if (!pastikanMasuk(context, ref, 'menyimpan fotografer favorit')) return;
          try {
            await ref.read(favoritLokalProvider.notifier).ubah(k);
          } on GalatApi catch (g) {
            if (context.mounted) tampilPesan(context, g.pesan);
          }
        },
        child: SizedBox(
          width: ukuran,
          height: ukuran,
          child: Icon(
            aktif ? Ikon.hatiPenuh : Ikon.hati,
            size: ukuran * 0.5,
            color: aktif ? CiisWarna.merah : CiisWarna.teksUtama,
            semanticLabel: aktif ? 'Hapus dari favorit' : 'Simpan ke favorit',
          ),
        ),
      ),
    );
  }
}

/// Fitur yang butuh akun: tamu diajak masuk dulu (layar C006 Diminta masuk).
bool pastikanMasuk(BuildContext context, WidgetRef ref, String untuk) {
  if (ref.read(sesiProvider).status == StatusSesi.masuk) return true;
  showModalBottomSheet<void>(
    context: context,
    builder: (c) => Padding(
      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Masuk dulu, ya', style: gayaJudul(22)),
          const SizedBox(height: 4),
          Text(
            'Kamu perlu akun untuk $untuk. Cukup nomor HP, tanpa password.',
            style: gaya(15, FontWeight.w500, warna: CiisWarna.teksKedua),
          ),
          const SizedBox(height: CiisJarak.lg),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              ruteSebelumMasuk = GoRouterState.of(context).uri.toString();
              context.push('/masuk');
            },
            child: const Text('Masuk atau daftar'),
          ),
          const SizedBox(height: CiisJarak.sm),
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Center(child: Text('Nanti saja')),
          ),
        ],
      ),
    ),
  );
  return false;
}

void tampilPesan(BuildContext context, String pesan) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(pesan)));
}

/// Kartu besar di hasil pencarian (C027).
class KartuHasil extends StatelessWidget {
  const KartuHasil(this.k, {super.key, this.disorot = false});
  final KartuFotografer k;
  final bool disorot;

  @override
  Widget build(BuildContext context) => Material(
    color: CiisWarna.latar,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CiisSudut.kartu),
      side: BorderSide(color: disorot ? CiisWarna.kuning : CiisWarna.garis),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/fotografer/${k.slug}'),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(aspectRatio: 2.38, child: FotoJaringan(k.sampul, radius: CiisSudut.kartu - 8)),
                Positioned(left: 10, top: 10, child: LabelRating(k)),
                Positioned(right: 10, top: 10, child: TombolHati(k)),
                if (disorot)
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: CiisWarna.kuning, borderRadius: BorderRadius.circular(CiisSudut.penuh)),
                      child: Text('Disorot', style: gaya(11.5, FontWeight.w800)),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            NamaTerverifikasi(k.nama, ukuran: 16.5),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (k.jarakKm != null) ...[
                                  const Icon(Ikon.arah, size: 14, color: CiisWarna.teksKedua),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: Text(
                                    k.jarakKm == null ? 'Surabaya' : '±${k.jarakKm} km dari lokasimu',
                                    style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Harga paket termurah: kategori di atas, angka di bawah (desain Hasil pencarian).
                          Text(k.labelHarga, style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
                          Text(rupiah(k.harga), style: gaya(16, FontWeight.w900)),
                        ],
                      ),
                    ],
                  ),
                  // Satu lencana saja: Instant booking lebih berguna saat memilih, lalu Berpengalaman.
                  if (k.instan || k.berpengalaman) ...[
                    const SizedBox(height: 8),
                    k.instan ? const LabelKecil('Instant booking', Ikon.kilat) : const LabelKecil('Berpengalaman', Ikon.medali, kuning: true),
                  ],
                  if (k.tanggalKosong.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text('Kosong bulan ini', style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
                        const SizedBox(width: 4),
                        for (final t in k.tanggalKosong.take(3)) _Pil('${namaHari(t).substring(0, 3)} ${t.day}'),
                        if (k.tanggalKosong.length > 3)
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text('+${k.tanggalKosong.length - 3}', style: gaya(12, FontWeight.w700, warna: CiisWarna.teksKedua)),
                          ),
                      ],
                    ),
                  ],
                  if (k.jamKosong.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text('Jam kosong', style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
                        const SizedBox(width: 8),
                        for (final t in k.jamKosong.take(3)) _Pil(jam(t)),
                        if (k.jamKosong.length > 3)
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text('+${k.jamKosong.length - 3}', style: gaya(12, FontWeight.w700, warna: CiisWarna.teksKedua)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Pil kecil jam atau tanggal kosong di kartu Hasil.
class _Pil extends StatelessWidget {
  const _Pil(this.teks);
  final String teks;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: CiisWarna.permukaanHalus,
        borderRadius: BorderRadius.circular(CiisSudut.penuh),
        border: Border.all(color: CiisWarna.garis),
      ),
      child: Text(teks, style: gaya(12, FontWeight.w800)),
    ),
  );
}

/// Nama fotografer dengan tanda terverifikasi.
class NamaTerverifikasi extends StatelessWidget {
  const NamaTerverifikasi(this.nama, {super.key, this.ukuran = 16, this.judul = false, this.baris = 1});
  final String nama;
  final double ukuran;
  final bool judul;
  final int baris;

  @override
  Widget build(BuildContext context) {
    final gayaNama = judul ? gayaJudul(ukuran) : gaya(ukuran, FontWeight.w800);
    final lencana = Icon(Ikon.lencana, size: ukuran * 0.95, semanticLabel: 'Terverifikasi');
    // Satu baris: hanya nama yang dipotong "...", tanda terverifikasi tetap terlihat.
    if (baris == 1) {
      return Row(
        children: [
          Flexible(child: Text(nama, style: gayaNama, maxLines: 1, overflow: TextOverflow.ellipsis)),
          SizedBox(width: ukuran * 0.25),
          lencana,
        ],
      );
    }
    return _namaBanyakBaris(gayaNama, lencana);
  }

  Widget _namaBanyakBaris(TextStyle gayaNama, Widget lencana) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: '$nama '),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: lencana,
        ),
      ],
    ),
    maxLines: baris,
    overflow: TextOverflow.ellipsis,
    style: gayaNama,
  );
}

/// Kartu fotografer populer di grid 2 kolom Beranda (desain Beranda 6 Des).
class KartuPopuler extends StatelessWidget {
  const KartuPopuler(this.k, {super.key});
  final KartuFotografer k;

  @override
  Widget build(BuildContext context) => Material(
    color: CiisWarna.latar,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CiisSudut.kartu),
      side: const BorderSide(color: CiisWarna.garis),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/fotografer/${k.slug}'),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SizedBox(height: 118, width: double.infinity, child: FotoJaringan(k.sampul, radius: CiisSudut.kartu - 5)),
                Positioned(right: 6, top: 6, child: TombolHati(k, ukuran: 32)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NamaTerverifikasi(k.nama, ukuran: 14),
                  const SizedBox(height: 4),
                  // Rating dan kategori satu baris supaya kartu tidak padat.
                  Row(
                    children: [
                      const Icon(Ikon.bintang, size: 12, color: CiisWarna.kuningTua),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${k.jumlahUlasan == 0 ? 'Baru' : '${angkaKoma(k.rating)} (${k.jumlahUlasan})'} · ${k.labelHarga}',
                          style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(rupiah(k.harga), style: gaya(15, FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Kartu kecil "Masih kosong akhir pekan ini" di Beranda: harga dan jam kosong Sabtu atau Minggu.
class KartuKosongAkhirPekan extends StatelessWidget {
  const KartuKosongAkhirPekan(this.k, {super.key});
  final KartuFotografer k;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 188,
    child: Material(
      color: CiisWarna.latar,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CiisSudut.kartu),
        side: const BorderSide(color: CiisWarna.garis),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/fotografer/${k.slug}'),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  SizedBox(height: 92, width: double.infinity, child: FotoJaringan(k.sampul, radius: CiisSudut.kartu - 5)),
                  Positioned(left: 6, top: 6, child: LabelRating(k)),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k.nama, style: gaya(14, FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '${k.kategori?.split(' & ').first ?? 'Paket'} · '),
                          TextSpan(text: rupiah(k.harga), style: gaya(12, FontWeight.w900, warna: CiisWarna.tinta)),
                        ],
                      ),
                      style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (k.kosongPada != null) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: CiisWarna.hijauMuda, borderRadius: BorderRadius.circular(CiisSudut.penuh)),
                        child: Text(
                          '${namaHari(k.kosongPada!).substring(0, 3)}, ${k.jumlahJamKosong} jam kosong',
                          style: gaya(11.5, FontWeight.w800, warna: CiisWarna.hijau),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Kartu kecil "Terakhir dilihat" (C022).
class KartuTerakhir extends StatelessWidget {
  const KartuTerakhir(this.k, {super.key});
  final KartuFotografer k;

  @override
  Widget build(BuildContext context) => Material(
    color: CiisWarna.latar,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
      side: const BorderSide(color: CiisWarna.garis),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/fotografer/${k.slug}'),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FotoJaringan(k.sampul, radius: 12, lebar: 48, tinggi: 48),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(k.nama, style: gaya(14, FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(rupiah(k.harga), style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    ),
  );
}

/// Keadaan kosong atau gagal: ikon dalam lingkaran, judul, kalimat, dan tombol (C030, C031).
class KeadaanLayar extends StatelessWidget {
  const KeadaanLayar({
    super.key,
    required this.ikon,
    required this.judul,
    required this.isi,
    this.tombol,
    this.onTombol,
    this.tautan,
    this.onTautan,
  });
  final IconData ikon;
  final String judul;
  final String isi;
  final String? tombol;
  final VoidCallback? onTombol;
  final String? tautan;
  final VoidCallback? onTautan;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.md),
    child: Column(
      children: [
        const Spacer(),
        Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(color: CiisWarna.permukaanRedup, shape: BoxShape.circle),
          child: Icon(ikon, size: 32),
        ),
        const SizedBox(height: CiisJarak.lg),
        Text(judul, style: gayaJudul(24), textAlign: TextAlign.center),
        const SizedBox(height: CiisJarak.sm),
        Text(
          isi,
          style: gaya(15, FontWeight.w500, warna: CiisWarna.teksKedua),
          textAlign: TextAlign.center,
        ),
        const Spacer(flex: 2),
        if (tombol != null) FilledButton(onPressed: onTombol, child: Text(tombol!)),
        if (tautan != null) ...[const SizedBox(height: CiisJarak.sm), TextButton(onPressed: onTautan, child: Text(tautan!))],
      ],
    ),
  );
}

/// Galat jadi keadaan layar Gagal memuat atau Tidak ada koneksi.
KeadaanLayar keadaanGagal(Object e, VoidCallback ulangi) {
  final g = e is GalatApi ? e : null;
  final offline = g?.kode == 'tanpa_koneksi';
  return KeadaanLayar(
    ikon: offline ? Ikon.tanpaSinyal : Ikon.peringatan,
    judul: offline ? 'Tidak ada koneksi' : 'Gagal memuat',
    isi: g?.pesan ?? 'Ada gangguan. Coba lagi sebentar lagi.',
    tombol: 'Coba lagi',
    onTombol: ulangi,
  );
}

/// Kepala lembar bawah: judul besar dan tombol tutup bulat (C025, C026, C028, C029).
class KepalaLembar extends StatelessWidget {
  const KepalaLembar(this.judul, {super.key});
  final String judul;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, 16, CiisJarak.sm),
    child: Row(
      children: [
        Expanded(child: Text(judul, style: gayaJudul(22))),
        IconButton.filledTonal(
          onPressed: () => Navigator.pop(context),
          style: IconButton.styleFrom(backgroundColor: CiisWarna.permukaanRedup),
          icon: const Icon(Ikon.silang, size: 18),
          tooltip: 'Tutup',
        ),
      ],
    ),
  );
}
