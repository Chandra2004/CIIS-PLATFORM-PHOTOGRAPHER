import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/format.dart';
import '../../core/galat.dart';
import '../../ui/ikon.dart';
import '../cari/model_cari.dart';
import '../cari/widget_cari.dart';
import 'layar_isi_pesanan.dart';
import 'layar_metode_bayar.dart';
import 'model_pesan.dart';
import 'repo_pesan.dart';

String _sisa(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  final j = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final dt = s % 60;
  return j > 0
      ? '$j:${m.toString().padLeft(2, '0')}:${dt.toString().padLeft(2, '0')}'
      : '${m.toString().padLeft(2, '0')}:${dt.toString().padLeft(2, '0')}';
}

/// Ringkasan pesanan sebelum bayar (C191). Rincian dihitung ulang server, termasuk voucher.
class LayarRingkasan extends ConsumerStatefulWidget {
  const LayarRingkasan({super.key, required this.isian, required this.profil, required this.jenis});
  final IsianPesanan isian;
  final ProfilFotografer profil;
  final String jenis;
  @override
  ConsumerState<LayarRingkasan> createState() => _LayarRingkasanState();
}

class _LayarRingkasanState extends ConsumerState<LayarRingkasan> {
  late Future<Rincian> _rincian = ref.read(repoPesanProvider).hitung(widget.isian);
  bool _memproses = false;

  /// Pilihan di layar Pilih metode; null = metode terakhir (pelanggan baru QRIS).
  String? _metode;

  Future<void> _bayar(String metode) async {
    setState(() => _memproses = true);
    try {
      final p = await ref.read(repoPesanProvider).buat(widget.isian, metode);
      if (!mounted) return;
      // Layar bayar (C046 sampai C048) adalah layar status pesanan yang masih menunggu bayar.
      context.pushReplacement('/pesan/status/${p.kode}');
    } on GalatApi catch (g) {
      if (!mounted) return;
      _halangan(g);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  void _halangan(GalatApi g) {
    switch (g.kode) {
      case 'jam_sudah_dipesan':
        context.pushReplacement('/pesan/halangan', extra: (galat: g, isian: widget.isian, profil: widget.profil));
      case 'batas_menunggu_bayar' || 'pemesanan_dijeda':
        context.push('/pesan/halangan', extra: (galat: g, isian: widget.isian, profil: widget.profil));
      default:
        tampilPesan(context, g.pesan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.isian;
    final p = widget.profil;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali'),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ringkasan pesanan', style: gaya(17, FontWeight.w900)),
            Text('Cek dulu sebelum bayar', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
          ],
        ),
      ),
      body: FutureBuilder(
        future: _rincian,
        builder: (context, snap) {
          if (snap.hasError) {
            final g = snap.error;
            if (g is GalatApi && g.kode == 'jam_sudah_dipesan') {
              WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _halangan(g) : null);
            }
            return keadaanGagal(g!, () => setState(() => _rincian = ref.read(repoPesanProvider).hitung(i)));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final r = snap.data!;
          Widget baris(String kiri, String kanan, {bool tebalBaris = false}) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    kiri,
                    style: gaya(
                      tebalBaris ? 16 : 14.5,
                      tebalBaris ? FontWeight.w900 : FontWeight.w600,
                      warna: tebalBaris ? CiisWarna.teksUtama : CiisWarna.teksKedua,
                    ),
                  ),
                ),
                Text(kanan, style: gaya(tebalBaris ? 17 : 14.5, tebalBaris ? FontWeight.w900 : FontWeight.w800)),
              ],
            ),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, CiisJarak.lg),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: CiisWarna.garis),
                  borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                ),
                child: Row(
                  children: [
                    FotoJaringan(p.kartu.sampul, radius: 12, lebar: 56, tinggi: 56),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.kartu.nama, style: gaya(15.5, FontWeight.w800)),
                          Text(
                            [r.namaPaket, '${r.lamaJam} jam', '${r.jatahEdit} foto edit', ?r.keteranganPaket].join(', '),
                            style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.kartuKecil)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Ikon.kalender, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${tanggalPanjang(i.tanggal)}, ${jam(i.jamMulai)} sampai ${jam(r.jamSelesai)}',
                            style: gaya(14, FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Ikon.pin, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(i.lokasi, style: gaya(14, FontWeight.w700))),
                      ],
                    ),
                  ],
                ),
              ),
              if (i.kodeVoucher != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: CiisWarna.kuningMuda, borderRadius: BorderRadius.circular(CiisSudut.kartuKecil)),
                  child: Row(
                    children: [
                      const Icon(Ikon.tiket, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${i.kodeVoucher} dipakai', style: gaya(14.5, FontWeight.w800))),
                      InkWell(
                        onTap: () => context.pop(),
                        child: Text('Ganti', style: gaya(13.5, FontWeight.w800).copyWith(decoration: TextDecoration.underline)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              baris(r.namaPaket, rupiah(r.hargaPaket)),
              if (r.potongan > 0) baris('Voucher', '-${rupiah(r.potongan)}'),
              baris('Biaya layanan', rupiah(0)),
              const Divider(height: 20),
              baris('Total', rupiah(r.total), tebalBaris: true),
              const SizedBox(height: 4),
              Text('Ini yang kamu bayar. Tanpa biaya tambahan.', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
              const SizedBox(height: 16),
              // Metode terakhir terpilih otomatis; pelanggan baru disarankan QRIS (RULES 48).
              _BarisAksi(
                ikon: Ikon.dompet,
                judul: namaMetode(_metode ?? metodeTersedia(r.metodeTerakhir)),
                sub: _metode != null ? null : (r.metodeTerakhir == null ? 'Disarankan' : 'Terakhir dipakai'),
                aksi: 'Ganti metode',
                onAksi: () async {
                  final m = await pilihMetode(context, _metode ?? metodeTersedia(r.metodeTerakhir));
                  if (m != null && mounted) setState(() => _metode = m);
                },
              ),
              if (r.aturanBatal != null) ...[
                const SizedBox(height: 8),
                _BarisAksi(ikon: Ikon.kalender, judul: r.aturanBatal!, aksi: 'Rincian', onAksi: () => _rincianBatal(context)),
              ],
              const SizedBox(height: 16),
              const KotakInfoKecil('Uangmu ditahan Ciis sampai foto kamu terima. Jam ditahan 15 menit setelah kamu lanjut ke pembayaran.'),
            ],
          );
        },
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: CiisWarna.garis)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 16),
            child: FilledButton(
              onPressed: _memproses
                  ? null
                  : () async {
                      final r = await _rincian;
                      await _bayar(_metode ?? metodeTersedia(r.metodeTerakhir));
                    },
              child: _memproses
                  ? const SizedBox(width: 24, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [Icon(Ikon.gembok, size: 18), SizedBox(width: 8), Text('Lanjut ke pembayaran')],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Status setelah membayar (C049, C050, C133, C052, C051), dan layar bayar selama menunggu (C046 sampai C048).
/// Rincian aturan batal (RULES bagian 3) dalam lembar bawah.
void _rincianBatal(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  builder: (_) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KepalaLembar('Aturan batal'),
          for (final (kapan, uang) in const [
            ('7 hari atau lebih sebelum sesi', 'Uang kembali penuh, dikurangi biaya pembayaran'),
            ('2 sampai 6 hari sebelum sesi', 'Uang kembali 50%'),
            ('Sehari sebelum atau di hari sesi', 'Uang tidak kembali'),
            ('Fotografer yang membatalkan', 'Uang kembali 100%'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kapan, style: gaya(14, FontWeight.w800)),
                  Text(uang, style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                ],
              ),
            ),
        ],
      ),
    ),
  ),
);

/// Baris berbingkai dengan ikon, teks, dan tautan aksi di kanan (metode bayar, aturan batal).
class _BarisAksi extends StatelessWidget {
  const _BarisAksi({required this.ikon, required this.judul, this.sub, required this.aksi, required this.onAksi});
  final IconData ikon;
  final String judul;
  final String? sub;
  final String aksi;
  final VoidCallback onAksi;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      border: Border.all(color: CiisWarna.garis),
      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
    ),
    child: Row(
      children: [
        Icon(ikon, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: judul, style: gaya(14, FontWeight.w800)),
                if (sub != null)
                  TextSpan(
                    text: ' · $sub',
                    style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                  ),
              ],
            ),
          ),
        ),
        InkWell(
          onTap: onAksi,
          child: Text(aksi, style: gaya(13.5, FontWeight.w800).copyWith(decoration: TextDecoration.underline)),
        ),
      ],
    ),
  );
}

class LayarStatusBayar extends ConsumerStatefulWidget {
  const LayarStatusBayar({super.key, required this.kode});
  final String kode;
  @override
  ConsumerState<LayarStatusBayar> createState() => _LayarStatusBayarState();
}

class _LayarStatusBayarState extends ConsumerState<LayarStatusBayar> with WidgetsBindingObserver {
  Pesanan? _p;
  GalatApi? _galat;
  bool _mengecek = false;
  Timer? _detik;
  Timer? _ulang;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cek();
    _detik = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
    // Selama belum ada keputusan, status dicek berkala (notifikasi Midtrans bisa datang belakangan).
    _ulang = Timer.periodic(const Duration(seconds: 5), (_) {
      final s = _p?.status;
      if (s == null || s == 'menunggu_pembayaran' || s == 'menunggu_konfirmasi') _cek(diam: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detik?.cancel();
    _ulang?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _cek();
  }

  Future<void> _cek({bool diam = false, bool beriTahu = false}) async {
    if (_mengecek) return;
    if (!diam) setState(() => _mengecek = true);
    _mengecek = true;
    try {
      final p = await ref.read(repoPesanProvider).statusBayar(widget.kode);
      if (mounted && beriTahu && p.menungguBayar && p.bayar?.status == 'pending') {
        tampilPesan(context, 'Pembayaran belum masuk. Kalau sudah bayar, tunggu sebentar, layar ini pindah sendiri.');
      }
      if (mounted) {
        setState(() {
          _p = p;
          _galat = null;
        });
      }
    } on GalatApi catch (g) {
      if (mounted && !diam) setState(() => _galat = g);
    } finally {
      _mengecek = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _gantiMetode() async {
    final m = await pilihMetode(context, metodeTersedia(_p?.bayar?.metode));
    if (m == null || !mounted) return;
    setState(() => _mengecek = true);
    try {
      final p = await ref.read(repoPesanProvider).gantiMetode(widget.kode, m);
      if (mounted) setState(() => _p = p);
    } on GalatApi catch (g) {
      if (mounted) tampilPesan(context, g.pesan);
      await _cek(diam: true);
    } finally {
      if (mounted) setState(() => _mengecek = false);
    }
  }

  Future<void> _batalkan() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Batalkan pesanan?'),
        content: const Text('Jam yang ditahan dilepas dan kamu belum membayar apa pun.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Tidak')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ya, batalkan')),
        ],
      ),
    );
    if (ya != true) return;
    try {
      final p = await ref.read(repoPesanProvider).batalkan(widget.kode);
      if (mounted) setState(() => _p = p);
    } on GalatApi catch (g) {
      if (mounted) tampilPesan(context, g.pesan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: () => context.go('/beranda'), icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali ke beranda'),
        title: Text(
          p != null && p.menungguBayar && !p.bayarDitolak ? judulBayar(p.bayar?.metode) : 'Pembayaran',
          style: gaya(17, FontWeight.w900),
        ),
        actions: [
          if (p != null && p.menungguBayar && !p.bayarDitolak)
            PopupMenuButton<void>(
              itemBuilder: (_) => [PopupMenuItem(onTap: _batalkan, child: const Text('Batalkan pesanan'))],
            ),
        ],
      ),
      body: p == null ? (_galat == null ? const Center(child: CircularProgressIndicator()) : keadaanGagal(_galat!, _cek)) : _isi(p),
    );
  }

  Widget _isi(Pesanan p) {
    final sekarang = DateTime.now();
    Widget tombol(String label, VoidCallback? aksi) => FilledButton(
      onPressed: aksi,
      child: _mengecek && label == 'Cek status'
          ? const SizedBox(width: 24, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
          : Text(label),
    );
    Widget tautan(String label, VoidCallback aksi) => TextButton(
      onPressed: aksi,
      child: Text(label, style: gaya(14.5, FontWeight.w700, warna: CiisWarna.teksKedua)),
    );

    switch (p.status) {
      case 'terjadwal':
        return _Status(
          ikon: Ikon.centang,
          latarIkon: CiisWarna.hijauMuda,
          warnaIkon: CiisWarna.hijau,
          judul: 'Pesanan terjadwal',
          isi: 'Jadwalmu sudah dikunci.',
          tengah: _KartuRingkas(p),
          bawah: [
            tombol('Lihat detail pesanan', () => context.go('/pesanan/${p.kode}')),
            tautan('Kembali ke beranda', () => context.go('/beranda')),
          ],
        );
      case 'menunggu_konfirmasi':
        final sisa = (p.konfirmasiSebelum ?? sekarang).difference(sekarang);
        return _Status(
          ikon: Ikon.jamPasir,
          latarIkon: CiisWarna.kuningMuda,
          judul: 'Menunggu konfirmasi',
          isi: '${p.fotografer.nama.split(' ').first} menjawab maksimal 2 jam. Ditolak? Uang kembali.',
          tengah: _KotakHitung(label: 'Sisa waktu konfirmasi', sisa: sisa, total: const Duration(hours: 2)),
          bawah: [
            tombol('Lihat detail pesanan', () => context.go('/pesanan/${p.kode}')),
            tautan('Kembali ke beranda', () => context.go('/beranda')),
          ],
        );
      case 'kedaluwarsa':
        return _Status(
          ikon: Ikon.hitungMundur,
          latarIkon: CiisWarna.permukaanRedup,
          judul: 'Waktu bayar habis',
          isi: 'Pesanan dibatalkan. Kamu bisa pesan ulang.',
          bawah: [
            tombol('Pesan ulang', () => context.go('/fotografer/${p.fotografer.slug}')),
            tautan('Kembali ke beranda', () => context.go('/beranda')),
          ],
        );
      case 'dibatalkan':
        final ditolak = p.alasanBatal != null && p.alasanBatal != 'dibatalkan_sebelum_bayar';
        return _Status(
          ikon: Ikon.kalenderSilang,
          latarIkon: CiisWarna.permukaanRedup,
          judul: ditolak ? '${p.fotografer.nama.split(' ').first} tidak bisa di jam itu' : 'Pesanan dibatalkan',
          isi: ditolak
              ? 'Uangmu kembali penuh. Cari fotografer lain yang masih kosong.'
              : 'Jam sudah dilepas. Kamu belum membayar apa pun.',
          bawah: [tombol('Cari fotografer lain', () => context.go('/beranda')), tautan('Nanti saja', () => context.go('/beranda'))],
        );
      default:
        final sisa = (p.bayarSebelum ?? sekarang).difference(sekarang);
        if (p.bayarDitolak) {
          return _Status(
            ikon: Ikon.kartuBayar,
            latarIkon: CiisWarna.merahMuda,
            warnaIkon: CiisWarna.merah,
            judul: 'Pembayaran gagal',
            isi:
                'Bank menolak atau saldo tidak cukup. Uangmu tidak terpotong. Jam masih ditahan ${sisa.inMinutes < 1 ? 'kurang dari 1' : sisa.inMinutes} menit lagi.',
            tengah: _Lencana(_sisa(sisa)),
            bawah: [tombol('Coba metode lain', _mengecek ? null : _gantiMetode), tautan('Batalkan pesanan', _batalkan)],
          );
        }
        return PetunjukBayarIsi(
          p: p,
          sisa: _sisa(sisa),
          mengecek: _mengecek,
          onSudahBayar: () => _cek(beriTahu: true),
          onGantiMetode: _gantiMetode,
        );
    }
  }
}

class _Status extends StatelessWidget {
  const _Status({
    required this.ikon,
    required this.latarIkon,
    this.warnaIkon = CiisWarna.teksUtama,
    required this.judul,
    required this.isi,
    this.tengah,
    required this.bawah,
  });
  final IconData ikon;
  final Color latarIkon;
  final Color warnaIkon;
  final String judul;
  final String isi;
  final Widget? tengah;
  final List<Widget> bawah;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(color: latarIkon, shape: BoxShape.circle),
              child: Icon(ikon, size: 32, color: warnaIkon),
            ),
          ),
          const SizedBox(height: CiisJarak.lg),
          Text(judul, style: gayaJudul(24), textAlign: TextAlign.center),
          const SizedBox(height: CiisJarak.sm),
          Text(
            isi,
            style: gaya(15, FontWeight.w500, warna: CiisWarna.teksKedua, tinggi: 1.5),
            textAlign: TextAlign.center,
          ),
          if (tengah != null) ...[const SizedBox(height: CiisJarak.lg), tengah!],
          const Spacer(flex: 2),
          ...bawah,
        ],
      ),
    ),
  );
}

class _Lencana extends StatelessWidget {
  const _Lencana(this.teks);
  final String teks;
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(color: CiisWarna.permukaanRedup, borderRadius: BorderRadius.circular(CiisSudut.penuh)),
      child: Text(teks, style: gaya(15, FontWeight.w900)),
    ),
  );
}

class _KotakHitung extends StatelessWidget {
  const _KotakHitung({required this.label, required this.sisa, required this.total});
  final String label;
  final Duration sisa;
  final Duration total;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: CiisWarna.garis),
      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
    ),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
            ),
            Text(_sisa(sisa), style: gaya(18, FontWeight.w900)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (sisa.inSeconds / total.inSeconds).clamp(0, 1).toDouble(),
            minHeight: 6,
            backgroundColor: CiisWarna.permukaanRedup,
            color: CiisWarna.kuning,
          ),
        ),
      ],
    ),
  );
}

class _KartuRingkas extends StatelessWidget {
  const _KartuRingkas(this.p);
  final Pesanan p;
  @override
  Widget build(BuildContext context) {
    Widget baris(String kiri, String kanan) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(kiri, style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              kanan,
              style: gaya(13.5, FontWeight.w800),
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: CiisWarna.garis),
        borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
      ),
      child: Column(
        children: [
          baris('Fotografer', p.fotografer.nama),
          baris('Jadwal', '${tanggalPendek(p.tanggal)}, ${jam(p.jamMulai)}'),
          baris('Lokasi', p.lokasi),
          baris('Dibayar', rupiah(p.total)),
        ],
      ),
    );
  }
}

/// Halangan saat memesan: jam keburu dipesan (C132), batas 2 pesanan menunggu bayar (C044), dijeda 24 jam (C053).
class LayarHalangan extends StatelessWidget {
  const LayarHalangan({super.key, required this.galat, required this.isian, required this.profil});
  final GalatApi galat;
  final IsianPesanan isian;
  final ProfilFotografer profil;

  @override
  Widget build(BuildContext context) {
    final data = galat.data;
    final Widget isi = switch (galat.kode) {
      'jam_sudah_dipesan' => _Status(
        ikon: Ikon.kalenderSilang,
        latarIkon: CiisWarna.merahMuda,
        warnaIkon: CiisWarna.merah,
        judul: 'Jam ini baru saja dipesan',
        isi:
            'Pelanggan lain membayar lebih dulu untuk ${tanggalSedang(isian.tanggal)} ${jam(isian.jamMulai)}. Uangmu belum terpotong. Pilih jam lain.',
        bawah: [
          FilledButton(onPressed: () => context.pop(), child: const Text('Pilih jam lain')),
          TextButton(onPressed: () => context.go('/beranda'), child: const Text('Cari fotografer lain')),
        ],
      ),
      'pemesanan_dijeda' => _Status(
        ikon: Ikon.telapak,
        latarIkon: CiisWarna.permukaanRedup,
        judul: 'Pemesanan dijeda 24 jam',
        isi: '3 pesanan tidak dibayar hari ini.',
        tengah: data['until'] == null
            ? null
            : Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.isian)),
                  child: Column(
                    children: [
                      Text('Bisa memesan lagi', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                      Builder(
                        builder: (_) {
                          final t = DateTime.parse('${data['until']}').toLocal();
                          return Text(
                            '${tanggalSedang(t)}, ${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}',
                            style: gaya(17, FontWeight.w900),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
        bawah: [FilledButton(onPressed: () => context.go('/beranda'), child: const Text('Kembali ke beranda'))],
      ),
      _ => _Status(
        ikon: Ikon.jamPasir,
        latarIkon: CiisWarna.kuningMuda,
        judul: 'Selesaikan pembayaran dulu',
        isi: 'Bayar atau batalkan salah satunya dulu.',
        tengah: Column(
          children: [
            for (final o in (data['orders'] as List? ?? const []))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: CiisWarna.latar,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                    side: const BorderSide(color: CiisWarna.garis),
                  ),
                  child: ListTile(
                    onTap: () => context.push('/pesan/status/${o['code']}'),
                    leading: FotoJaringan(o['cover_url'] as String?, radius: 12, lebar: 48, tinggi: 48),
                    title: Text('${o['photographer']}', style: gaya(15, FontWeight.w800)),
                    subtitle: Text(
                      '${o['photo_type']}, ${tanggalSedang(DateTime.parse('${o['event_date']}'))}',
                      style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                    ),
                    trailing: const Icon(Ikon.caretKanan, size: 16),
                  ),
                ),
              ),
          ],
        ),
        bawah: [TextButton(onPressed: () => context.pop(), child: const Text('Kembali'))],
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text('Pesan dan bayar', style: gaya(17, FontWeight.w900))),
      body: isi,
    );
  }
}

/// Daftar pesanan di tab Pesanan (aktif dan selesai). Detail lengkap, pindah jadwal, dan batal ada di Tahap 2.
class TabPesananCiis extends ConsumerStatefulWidget {
  const TabPesananCiis({super.key});
  @override
  ConsumerState<TabPesananCiis> createState() => _TabPesananCiisState();
}

class _TabPesananCiisState extends ConsumerState<TabPesananCiis> {
  String _tab = 'aktif';

  @override
  Widget build(BuildContext context) {
    final daftar = ref.watch(daftarPesananProvider(_tab));
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 16),
            child: Text('Pesanan', style: gayaJudul(28)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
            child: Row(
              children: [
                ChipPil(label: 'Aktif', kecil: true, terpilih: _tab == 'aktif', onTap: () => setState(() => _tab = 'aktif')),
                const SizedBox(width: 8),
                ChipPil(label: 'Selesai', kecil: true, terpilih: _tab == 'selesai', onTap: () => setState(() => _tab = 'selesai')),
              ],
            ),
          ),
          Expanded(
            child: daftar.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => keadaanGagal(e, () => ref.invalidate(daftarPesananProvider(_tab))),
              data: (d) => d.isEmpty
                  ? KeadaanLayar(
                      ikon: Ikon.struk,
                      judul: _tab == 'aktif' ? 'Belum ada pesanan' : 'Belum ada riwayat',
                      isi: 'Pesanan yang kamu buat akan muncul di sini.',
                      tombol: 'Cari fotografer',
                      onTombol: () => context.push('/cari'),
                    )
                  : RefreshIndicator(
                      color: CiisWarna.tinta,
                      onRefresh: () async {
                        ref.invalidate(daftarPesananProvider(_tab));
                        await ref.read(daftarPesananProvider(_tab).future);
                      },
                      child: ListView.separated(
                        padding: const EdgeInsets.all(CiisJarak.tepiLayar),
                        itemCount: d.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => KartuPesanan(
                          d[i],
                          onTap: () => context.push(d[i].menungguBayar ? '/pesan/status/${d[i].kode}' : '/pesanan/${d[i].kode}'),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu pesanan untuk daftar Ciis dan Ciis Mitra.
class KartuPesanan extends StatelessWidget {
  const KartuPesanan(this.p, {super.key, required this.onTap, this.untukMitra = false});
  final Pesanan p;
  final VoidCallback onTap;
  final bool untukMitra;

  @override
  Widget build(BuildContext context) {
    final (latar, warna) = switch (p.status) {
      'terjadwal' => (CiisWarna.hijauMuda, CiisWarna.hijau),
      'menunggu_pembayaran' || 'menunggu_konfirmasi' => (CiisWarna.kuningMuda, CiisWarna.teksUtama),
      'dibatalkan' || 'kedaluwarsa' => (CiisWarna.permukaanRedup, CiisWarna.teksKedua),
      _ => (CiisWarna.permukaanHalus, CiisWarna.teksUtama),
    };
    return Material(
      color: CiisWarna.latar,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
        side: const BorderSide(color: CiisWarna.garis),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              FotoJaringan(p.fotografer.sampul, radius: 12, lebar: 52, tinggi: 52),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      untukMitra ? (p.pelanggan?.nama ?? '') : p.fotografer.nama,
                      style: gaya(15, FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${p.namaPaket}, ${p.lamaJam} jam, ${tanggalSedang(p.tanggal)} ${jam(p.jamMulai)}',
                      style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(rupiah(untukMitra ? (p.pendapatan ?? p.total) : p.total), style: gaya(14.5, FontWeight.w900)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: latar, borderRadius: BorderRadius.circular(CiisSudut.penuh)),
                    child: Text(
                      untukMitra && p.status == 'terjadwal' ? 'Sudah dibayar' : p.labelStatus,
                      style: gaya(11, FontWeight.w800, warna: warna),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Detail pesanan pelanggan (versi Tahap 1: status, jadwal, lokasi, rincian).
class LayarDetailPesanan extends ConsumerWidget {
  const LayarDetailPesanan({super.key, required this.kode});
  final String kode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_detailProvider(kode));
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.canPop() ? context.pop() : context.go('/beranda'),
          icon: const Icon(Ikon.panahKiri),
          tooltip: 'Kembali',
        ),
        title: Text('Detail pesanan', style: gaya(17, FontWeight.w900)),
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => keadaanGagal(e, () => ref.invalidate(_detailProvider(kode))),
        data: (p) => DetailPesananIsi(p),
      ),
    );
  }
}

final _detailProvider = FutureProvider.autoDispose.family<Pesanan, String>((ref, kode) => ref.read(repoPesanProvider).statusBayar(kode));

/// Isi detail pesanan, dipakai Ciis dan Ciis Mitra (M032).
class DetailPesananIsi extends StatelessWidget {
  const DetailPesananIsi(this.p, {super.key, this.untukMitra = false, this.bawah});
  final Pesanan p;
  final bool untukMitra;
  final Widget? bawah;

  @override
  Widget build(BuildContext context) {
    Widget info(IconData ikon, String label, String isi) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 18, color: CiisWarna.teksKedua),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
                Text(isi, style: gaya(15, FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
    Widget baris(String kiri, String kanan, {bool tebalBaris = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              kiri,
              style: gaya(
                tebalBaris ? 15 : 14,
                tebalBaris ? FontWeight.w900 : FontWeight.w600,
                warna: tebalBaris ? CiisWarna.teksUtama : CiisWarna.teksKedua,
              ),
            ),
          ),
          Text(kanan, style: gaya(tebalBaris ? 16 : 14, tebalBaris ? FontWeight.w900 : FontWeight.w800)),
        ],
      ),
    );
    final nama = untukMitra ? (p.pelanggan?.nama ?? '') : p.fotografer.nama;
    return ListView(
      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 4, CiisJarak.tepiLayar, CiisJarak.lg),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${p.namaPaket}, ${tanggalSedang(p.tanggal)}', style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: CiisWarna.permukaanRedup, borderRadius: BorderRadius.circular(CiisSudut.penuh)),
              child: Text(p.labelStatus, style: gaya(12, FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: CiisWarna.garis),
            borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: CiisWarna.kuningMuda,
                child: Text(nama.isEmpty ? '?' : nama[0].toUpperCase(), style: gaya(17, FontWeight.w900)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nama, style: gaya(16, FontWeight.w800)),
                    if (untukMitra && p.pelanggan?.sejak != null)
                      Text(
                        'Pelanggan sejak ${namaBulan(p.pelanggan!.sejak!.month)} ${p.pelanggan!.sejak!.year}',
                        style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                      )
                    else
                      Text('Kode pesanan ${p.kode}', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border.all(color: CiisWarna.garis),
            borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
          ),
          child: Column(
            children: [
              info(Ikon.jam, 'Jadwal', '${tanggalPanjang(p.tanggal)}, ${jam(p.jamMulai)} sampai ${jam(p.jamSelesai)}'),
              const Divider(),
              info(Ikon.foto, 'Paket', [p.namaPaket, '${p.lamaJam} jam', '${p.jatahEdit} foto edit', ?p.keteranganPaket].join(', ')),
              const Divider(),
              info(Ikon.pin, 'Lokasi', p.lokasi),
              if ((p.catatan ?? '').isNotEmpty) ...[const Divider(), info(Ikon.catatan, 'Catatan', p.catatan!)],
              const Divider(),
              info(
                Ikon.kotakCentang,
                'Izin portofolio',
                p.bolehPortofolio ? 'Boleh dipakai di portofolio' : 'Tidak boleh dipakai di portofolio',
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.kartuKecil)),
          child: Column(
            children: [
              baris(p.namaPaket, rupiah(p.hargaPaket)),
              if (p.potongan > 0) baris('Voucher ${p.kodeVoucher ?? ''}', '-${rupiah(p.potongan)}'),
              // Komisi = yang dibayar pelanggan dikurangi pendapatanmu (dihitung server, 0 untuk Pro).
              if (untukMitra) baris('Komisi Ciis', '-${rupiah(p.total - (p.pendapatan ?? p.total))}'),
              const Divider(height: 18),
              baris(
                untukMitra ? 'Pendapatanmu' : 'Total dibayar',
                rupiah(untukMitra ? (p.pendapatan ?? p.total) : p.total),
                tebalBaris: true,
              ),
            ],
          ),
        ),
        if (!untukMitra && p.menungguBayar) ...[
          const SizedBox(height: 16),
          FilledButton(onPressed: () => context.push('/pesan/status/${p.kode}'), child: const Text('Lanjutkan pembayaran')),
        ],
        ?bawah,
      ],
    );
  }
}
