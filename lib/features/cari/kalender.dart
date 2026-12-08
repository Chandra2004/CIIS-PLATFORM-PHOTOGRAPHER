import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/format.dart';
import '../../ui/ikon.dart';
import 'model_cari.dart';
import 'repo_cari.dart';
import 'widget_cari.dart';

DateTime get tanggalPalingCepat => hariIni().add(const Duration(days: 1));
DateTime get tanggalPalingLambat {
  final h = hariIni();
  return DateTime(h.year, h.month + 6, h.day);
}

/// Kalender satu bulan. Tanggal di luar besok sampai 6 bulan ke depan tidak bisa dipilih (RULES 2).
/// Dengan [status], tanggal penuh dan libur juga tidak bisa dipilih, dan tanggal yang masih kosong diberi titik kuning (C037).
class KalenderBulan extends StatelessWidget {
  const KalenderBulan({
    super.key,
    required this.bulan,
    required this.terpilih,
    required this.onPilih,
    required this.onGantiBulan,
    this.status,
  });
  final DateTime bulan;
  final DateTime? terpilih;
  final ValueChanged<DateTime> onPilih;
  final ValueChanged<DateTime> onGantiBulan;
  final Map<DateTime, StatusTanggal>? status;

  bool _bisa(DateTime t) {
    if (t.isBefore(tanggalPalingCepat) || t.isAfter(tanggalPalingLambat)) return false;
    final s = status?[t];
    return status == null || s == StatusTanggal.kosong || s == StatusTanggal.hampirPenuh;
  }

  @override
  Widget build(BuildContext context) {
    final awal = DateTime(bulan.year, bulan.month);
    final jumlahHari = DateTime(bulan.year, bulan.month + 1, 0).day;
    final geser = awal.weekday - 1;
    final bisaMundur = DateTime(bulan.year, bulan.month).isAfter(DateTime(tanggalPalingCepat.year, tanggalPalingCepat.month));
    final bisaMaju = DateTime(bulan.year, bulan.month + 1).isBefore(DateTime(tanggalPalingLambat.year, tanggalPalingLambat.month + 1));

    Widget tombolBulan(IconData ikon, bool aktif, int arah, String label) => IconButton.outlined(
      onPressed: aktif ? () => onGantiBulan(DateTime(bulan.year, bulan.month + arah)) : null,
      icon: Icon(ikon, size: 16),
      tooltip: label,
      style: IconButton.styleFrom(side: const BorderSide(color: CiisWarna.garis)),
    );

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text('${namaBulan(bulan.month)} ${bulan.year}', style: gaya(17, FontWeight.w900))),
            tombolBulan(Ikon.caretKiri, bisaMundur, -1, 'Bulan sebelumnya'),
            const SizedBox(width: 8),
            tombolBulan(Ikon.caretKanan, bisaMaju, 1, 'Bulan berikutnya'),
          ],
        ),
        const SizedBox(height: CiisJarak.md),
        Row(
          children: [
            for (final h in const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'])
              Expanded(
                child: Center(
                  child: Text(h, style: gaya(12.5, FontWeight.w700, warna: CiisWarna.teksKedua)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.1,
          children: [
            for (var i = 0; i < geser; i++) const SizedBox(),
            for (var d = 1; d <= jumlahHari; d++) _hari(DateTime(bulan.year, bulan.month, d)),
          ],
        ),
      ],
    );
  }

  Widget _hari(DateTime t) {
    final bisa = _bisa(t);
    final pilih = terpilih != null && DateUtils.isSameDay(t, terpilih);
    final s = status?[t];
    final adaTitik = status != null && bisa;
    return Semantics(
      button: bisa,
      selected: pilih,
      label: '${tanggalPanjang(t)}${s == StatusTanggal.penuh ? ', penuh' : ''}',
      child: InkResponse(
        onTap: bisa ? () => onPilih(t) : null,
        radius: 24,
        child: Center(
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: pilih ? CiisWarna.tinta : null, shape: BoxShape.circle),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${t.day}',
                  style: gaya(
                    15,
                    bisa ? FontWeight.w800 : FontWeight.w500,
                    warna: pilih ? CiisWarna.diAtasTinta : (bisa ? CiisWarna.teksUtama : const Color(0xFFC4C4CA)),
                  ),
                ),
                if (adaTitik)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(color: pilih ? CiisWarna.kuning : CiisWarna.kuningTua, shape: BoxShape.circle),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lembar Pilih tanggal acara (C026).
/// Penanda hasil pilihTanggal: orang memilih "Pakai tanggal fleksibel".
final tanggalFleksibel = DateTime(1970);

/// [bolehFleksibel]: tampilkan "Pakai tanggal fleksibel" (Cari dan Hasil). Isi pesanan tetap wajib tanggal.
Future<DateTime?> pilihTanggal(BuildContext context, {DateTime? awal, bool bolehFleksibel = false}) => showModalBottomSheet<DateTime>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _LembarTanggal(awal: awal, bolehFleksibel: bolehFleksibel),
);

class _LembarTanggal extends StatefulWidget {
  const _LembarTanggal({this.awal, this.bolehFleksibel = false});
  final DateTime? awal;
  final bool bolehFleksibel;
  @override
  State<_LembarTanggal> createState() => _LembarTanggalState();
}

class _LembarTanggalState extends State<_LembarTanggal> {
  late DateTime? _pilih = widget.awal;
  late DateTime _bulan = DateTime((widget.awal ?? tanggalPalingCepat).year, (widget.awal ?? tanggalPalingCepat).month);

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KepalaLembar('Tanggal acara'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KalenderBulan(
                bulan: _bulan,
                terpilih: _pilih,
                onPilih: (t) => setState(() => _pilih = t),
                onGantiBulan: (b) => setState(() => _bulan = b),
              ),
              const SizedBox(height: CiisJarak.sm),
              Text('Bisa pilih sampai 6 bulan ke depan.', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
              const SizedBox(height: CiisJarak.md),
              FilledButton(
                onPressed: _pilih == null ? null : () => Navigator.pop(context, _pilih),
                child: Text(_pilih == null ? 'Pilih tanggal' : 'Pilih ${tanggalSedang(_pilih!)}'),
              ),
              if (widget.bolehFleksibel)
                TextButton(
                  onPressed: () => Navigator.pop(context, tanggalFleksibel),
                  child: const Text('Pakai tanggal fleksibel'),
                ),
              const SizedBox(height: CiisJarak.md),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Lembar Jadwal kosong fotografer (C037). Hasil: tanggal yang dipilih untuk dipesan.
Future<DateTime?> lihatJadwalKosong(BuildContext context, {required String slug, required String namaDepan}) =>
    showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LembarJadwal(slug: slug, namaDepan: namaDepan),
    );

final ketersediaanProvider = FutureProvider.family<Map<DateTime, StatusTanggal>, (String, DateTime)>(
  (ref, k) => ref.read(repoCariProvider).ketersediaan(k.$1, k.$2),
);

class _LembarJadwal extends ConsumerStatefulWidget {
  const _LembarJadwal({required this.slug, required this.namaDepan});
  final String slug;
  final String namaDepan;
  @override
  ConsumerState<_LembarJadwal> createState() => _LembarJadwalState();
}

class _LembarJadwalState extends ConsumerState<_LembarJadwal> {
  DateTime? _pilih;
  DateTime _bulan = DateTime(tanggalPalingCepat.year, tanggalPalingCepat.month);

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(ketersediaanProvider((widget.slug, _bulan)));
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KepalaLembar('Jadwal kosong ${widget.namaDepan}'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    KalenderBulan(
                      bulan: _bulan,
                      terpilih: _pilih,
                      status: data.value ?? const {},
                      onPilih: (t) => setState(() => _pilih = t),
                      onGantiBulan: (b) => setState(() => _bulan = b),
                    ),
                    if (data.isLoading) const Positioned.fill(top: 60, child: Center(child: CircularProgressIndicator())),
                  ],
                ),
                if (data.hasError)
                  Text('Gagal memuat jadwal. Tutup lalu coba lagi.', style: gaya(13, FontWeight.w600, warna: CiisWarna.merah)),
                const SizedBox(height: CiisJarak.sm),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: CiisWarna.kuningTua, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text('Masih ada jam kosong', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                    const SizedBox(width: CiisJarak.md),
                    Text('22', style: gaya(12.5, FontWeight.w600, warna: const Color(0xFFC4C4CA))),
                    const SizedBox(width: 8),
                    Text('Penuh atau libur', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  ],
                ),
                const SizedBox(height: CiisJarak.md),
                FilledButton(
                  onPressed: _pilih == null ? null : () => Navigator.pop(context, _pilih),
                  child: Text(_pilih == null ? 'Pilih tanggal' : 'Pesan untuk ${tanggalPendek(_pilih!)}'),
                ),
                const SizedBox(height: CiisJarak.md),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
