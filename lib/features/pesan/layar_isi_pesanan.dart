import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/format.dart';
import '../../core/galat.dart';
import '../../core/lokasi.dart';
import '../../ui/ikon.dart';
import '../cari/kalender.dart';
import '../cari/model_cari.dart';
import '../cari/repo_cari.dart';
import '../cari/widget_cari.dart';
import 'layar_pilih_lokasi.dart';
import 'model_pesan.dart';
import 'repo_pesan.dart';

final jamKosongProvider = FutureProvider.autoDispose.family<List<String>, (String, DateTime, int)>(
  (ref, k) => ref.read(repoPesanProvider).jamKosong(k.$1, k.$2, k.$3),
);

/// Lembar Pilih paket: paket dikelompokkan per kategori. Hasil: paket yang dipilih, atau null kalau ditutup.
Future<Paket?> pilihPaket(BuildContext context, ProfilFotografer p, {int? terpilih}) => showModalBottomSheet<Paket>(
  context: context,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, 16),
        children: [
          Text('Pilih paket', style: gaya(19, FontWeight.w900)),
          for (final g in p.paket) ...[
            const SizedBox(height: 16),
            Text(g.kategori, style: gaya(13, FontWeight.w800, warna: CiisWarna.teksKedua)),
            for (final x in g.paket) ...[
              const SizedBox(height: 8),
              KartuPaket(paket: x, terpilih: x.id == terpilih, onTap: () => Navigator.pop(ctx, x)),
            ],
          ],
        ],
      ),
    ),
  ),
);

/// Satu paket: nama, durasi, foto edit, keterangan, dan harga tetap.
class KartuPaket extends StatelessWidget {
  const KartuPaket({super.key, required this.paket, this.terpilih = false, this.onTap, this.aksi});
  final Paket paket;
  final bool terpilih;
  final VoidCallback? onTap;
  final Widget? aksi;

  @override
  Widget build(BuildContext context) => Material(
    color: terpilih ? CiisWarna.kuningMuda : CiisWarna.latar,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
      side: BorderSide(color: terpilih ? CiisWarna.kuningTua : CiisWarna.garis, width: terpilih ? 1.5 : 1),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(paket.nama, style: gaya(15.5, FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(paket.rincian, style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(rupiah(paket.harga), style: gaya(16, FontWeight.w900)),
            if (aksi != null) ...[const SizedBox(width: 8), aksi!],
          ],
        ),
      ),
    ),
  );
}

/// Pesan dan bayar (C041): paket, tanggal, jam mulai, lokasi, catatan, izin portofolio, voucher, dan total.
class LayarIsiPesanan extends ConsumerStatefulWidget {
  const LayarIsiPesanan({super.key, required this.slug, this.tanggal, this.idPaket});
  final String slug;
  final DateTime? tanggal;
  final int? idPaket;
  @override
  ConsumerState<LayarIsiPesanan> createState() => _LayarIsiPesananState();
}

class _LayarIsiPesananState extends ConsumerState<LayarIsiPesanan> {
  late int? _idPaket = widget.idPaket;
  DateTime? _tanggal;
  late DateTime _bulan;
  String? _jam;
  ({String kode, String label, int Function(int) potongan})? _voucher;
  final _lokasi = TextEditingController();
  final _catatan = TextEditingController();
  bool _portofolio = true;
  String? _salahLokasi;

  /// Titik dari Pilih di peta. Dilepas kalau kolom lokasi diketik ulang, supaya titik tidak beda dengan teksnya.
  Titik? _titik;

  @override
  void initState() {
    super.initState();
    _tanggal = widget.tanggal;
    final awal = widget.tanggal ?? tanggalPalingCepat;
    _bulan = DateTime(awal.year, awal.month);
  }

  @override
  void dispose() {
    _lokasi.dispose();
    _catatan.dispose();
    super.dispose();
  }

  /// Paket terpilih: dari profil, atau paket termurah di kategori yang dicari, atau paket pertama.
  Paket? _paket(ProfilFotografer p) {
    final semua = p.semuaPaket;
    if (semua.isEmpty) return null;
    if (!semua.any((x) => x.id == _idPaket)) {
      final kategori = ref.read(filterCariProvider).kategoriId;
      final cocok = semua.where((x) => x.kategoriId == kategori).toList()..sort((a, b) => a.harga.compareTo(b.harga));
      _idPaket = (cocok.isEmpty ? semua.first : cocok.first).id;
    }
    return semua.firstWhere((x) => x.id == _idPaket);
  }

  Future<void> _pilihVoucher(ProfilFotografer p, Paket paket) async {
    // Lepas fokus kolom lokasi supaya keyboard tidak muncul lagi setelah lembar ditutup.
    FocusScope.of(context).unfocus();
    final hasil = await showModalBottomSheet<({String kode, String label, int Function(int) potongan})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LembarVoucher(idFotografer: p.kartu.id, namaFotografer: p.kartu.nama, idPaket: paket.id, terpilih: _voucher?.kode),
    );
    if (hasil != null) setState(() => _voucher = hasil.kode.isEmpty ? null : hasil);
  }

  Future<void> _gantiPaket(ProfilFotografer p, Paket sekarang) async {
    FocusScope.of(context).unfocus();
    final baru = await pilihPaket(context, p, terpilih: sekarang.id);
    if (baru == null || baru.id == sekarang.id || !mounted) return;
    setState(() {
      _idPaket = baru.id;
      _jam = null; // jam kosong bergantung pada durasi paket
    });
    // Voucher dengan minimal pesanan bisa jadi tidak berlaku lagi untuk paket lain.
    final v = _voucher;
    if (v != null) {
      ref.read(repoPesanProvider).cekVoucher(p.kartu.id, baru.id, v.kode).catchError((Object g) {
        if (mounted && _voucher?.kode == v.kode) {
          setState(() => _voucher = null);
          tampilPesan(context, g is GalatApi ? g.pesan : 'Voucher dilepas.');
        }
        return (kode: '', label: '', potongan: 0);
      });
    }
  }

  /// Pilih di peta (C042), lalu cek kota layanan fotografer (C136 kalau di luar).
  Future<void> _pilihDiPeta(ProfilFotografer p) async {
    FocusScope.of(context).unfocus();
    while (mounted) {
      final l = await Navigator.push<LokasiPeta>(context, MaterialPageRoute(builder: (_) => LayarPilihLokasi(awal: _titik)));
      if (l == null || !mounted) return;
      try {
        final j = await ref.read(repoPesanProvider).jangkauan(p.kartu.slug, l.titik.lat, l.titik.lng);
        if (!mounted) return;
        if (j.terjangkau) {
          setState(() {
            _titik = l.titik;
            _lokasi.text = l.teks;
            _salahLokasi = null;
          });
          return;
        }
        final ganti = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => LayarLokasiBelumTerjangkau(namaFotografer: p.kartu.namaPendek, kota: j.kota),
          ),
        );
        if (!mounted) return;
        if (ganti != true) {
          if (ganti == false) context.push('/cari');
          return;
        }
      } on GalatApi catch (g) {
        if (mounted) tampilPesan(context, g.pesan);
        return;
      }
    }
  }

  void _lanjut(ProfilFotografer p, Paket paket) {
    if (_tanggal == null) return tampilPesan(context, 'Pilih tanggal acara dulu.');
    if (_jam == null) return tampilPesan(context, 'Pilih jam mulai dulu.');
    if (_lokasi.text.trim().length < 3) {
      setState(() => _salahLokasi = 'Isi lokasi acara, misalnya nama gedung atau alamat.');
      return tampilPesan(context, 'Isi lokasi acara dulu.');
    }
    final isian = IsianPesanan(
      idFotografer: p.kartu.id,
      slug: p.kartu.slug,
      idPaket: paket.id,
      tanggal: _tanggal!,
      jamMulai: _jam!,
      kodeVoucher: _voucher?.kode,
      lokasi: _lokasi.text.trim(),
      catatan: _catatan.text,
      bolehPortofolio: _portofolio,
      lat: _titik?.lat,
      lng: _titik?.lng,
    );
    context.push('/pesan/ringkasan', extra: (isian: isian, profil: p, jenis: paket.nama));
  }

  @override
  Widget build(BuildContext context) {
    final profil = ref.watch(profilProvider(widget.slug));
    return Scaffold(
      body: profil.when(
        loading: () => const SafeArea(child: KerangkaDaftar(jumlah: 5)),
        error: (e, _) => SafeArea(child: keadaanGagal(e, () => ref.invalidate(profilProvider(widget.slug)))),
        data: (p) {
          final paket = _paket(p);
          if (paket == null) {
            return const SafeArea(
              child: KeadaanLayar(ikon: Ikon.kamera, judul: 'Belum ada paket', isi: 'Fotografer ini belum punya paket aktif.'),
            );
          }
          return _isi(p, paket);
        },
      ),
      bottomNavigationBar: switch (profil.value) {
        final p? when _paket(p) != null => _bilahBayar(p, _paket(p)!),
        _ => null,
      },
    );
  }

  Widget _bilahBayar(ProfilFotografer p, Paket paket) {
    final potongan = _voucher?.potongan(paket.harga) ?? 0;
    final total = paket.harga - potongan;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CiisWarna.latar,
        border: Border(top: BorderSide(color: CiisWarna.garis)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${paket.nama}, ${paket.jam} jam, ${paket.fotoEdit} foto edit',
                          style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                        ),
                        Text(
                          potongan > 0 ? 'Voucher -${rupiah(potongan)}' : 'Tanpa biaya layanan',
                          style: gaya(12.5, FontWeight.w800, warna: CiisWarna.hijau),
                        ),
                      ],
                    ),
                  ),
                  Text(rupiah(total), style: gaya(20, FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => _lanjut(p, paket),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [const Icon(Ikon.gembok, size: 18), const SizedBox(width: 8), Text('Bayar ${rupiah(total)}')],
                ),
              ),
              const SizedBox(height: 4),
              Text('QRIS, GoPay, virtual account', style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _isi(ProfilFotografer p, Paket paket) {
    final lama = paket.jam;
    final status = ref.watch(ketersediaanProvider((p.kartu.slug, _bulan)));
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, CiisJarak.lg),
        children: [
          Row(
            children: [
              IconButton.outlined(
                onPressed: () => context.pop(),
                icon: const Icon(Ikon.panahKiri, size: 20),
                tooltip: 'Kembali',
                style: IconButton.styleFrom(
                  side: const BorderSide(color: CiisWarna.garis),
                  fixedSize: const Size(46, 46),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pesan dan bayar', style: gaya(17, FontWeight.w900)),
                    Text(
                      p.kartu.nama,
                      style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          KartuPaket(
            paket: paket,
            terpilih: true,
            onTap: p.semuaPaket.length > 1 ? () => _gantiPaket(p, paket) : null,
            aksi: p.semuaPaket.length > 1
                ? Text('Ganti', style: gaya(13.5, FontWeight.w800).copyWith(decoration: TextDecoration.underline))
                : null,
          ),
          const SizedBox(height: 16),
          _Kartu(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KalenderBulan(
                  bulan: _bulan,
                  terpilih: _tanggal,
                  status: status.value ?? const {},
                  onPilih: (t) => setState(() {
                    _tanggal = t;
                    _jam = null;
                  }),
                  onGantiBulan: (b) => setState(() => _bulan = b),
                ),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: CiisWarna.kuningTua, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text('Masih ada jam kosong', style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
                    const SizedBox(width: 16),
                    Text('14', style: gaya(12, FontWeight.w600, warna: const Color(0xFFC4C4CA))),
                    const SizedBox(width: 8),
                    Text('Penuh atau libur', style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(_tanggal == null ? 'Jam mulai' : 'Jam mulai, ${tanggalTanpaTahun(_tanggal!)}', style: gaya(15, FontWeight.w800)),
          const SizedBox(height: 8),
          if (_tanggal == null)
            Text('Pilih tanggal dulu.', style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua))
          else
            ref
                .watch(jamKosongProvider((p.kartu.slug, _tanggal!, paket.id)))
                .when(
                  loading: () => Berdenyut(
                    child: GridView.count(
                      crossAxisCount: 4,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.9,
                      children: [for (var i = 0; i < 8; i++) const Kerangka(radius: CiisSudut.penuh)],
                    ),
                  ),
                  error: (e, _) =>
                      Text('Gagal memuat jam. Pilih ulang tanggalnya.', style: gaya(13.5, FontWeight.w600, warna: CiisWarna.merah)),
                  data: (daftar) => daftar.isEmpty
                      ? Text(
                          'Tidak ada jam kosong untuk $lama jam di tanggal ini. Pilih tanggal lain atau paket yang lebih singkat.',
                          style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                        )
                      : GridView.count(
                          crossAxisCount: 4,
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.45,
                          children: [
                            for (final t in daftar)
                              _KotakJam(mulai: t, lama: lama, terpilih: t == _jam, onTap: () => setState(() => _jam = t)),
                          ],
                        ),
                ),
          const SizedBox(height: 16),
          Text('Lokasi acara', style: gaya(15, FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            controller: _lokasi,
            onChanged: (_) {
              if (_salahLokasi != null || _titik != null) {
                setState(() {
                  _salahLokasi = null;
                  _titik = null;
                });
              }
            },
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              hintText: 'Nama gedung, taman, atau alamat',
              prefixIcon: const Icon(Ikon.pin, size: 20),
              errorText: _salahLokasi,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _pilihDiPeta(p),
              icon: Icon(_titik == null ? Ikon.peta : Ikon.centangLingkaran, size: 18),
              label: Text(_titik == null ? 'Pilih di peta' : 'Titik di peta terpasang · Ubah'),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _catatan,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(hintText: 'Catatan untuk fotografer (opsional), misalnya jumlah orang atau gaya foto'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _portofolio,
            onChanged: (v) => setState(() => _portofolio = v),
            title: Text('Izinkan fotografer memakai fotoku untuk portofolio', style: gaya(14.5, FontWeight.w700)),
          ),
          const SizedBox(height: 8),
          Material(
            color: _voucher == null ? CiisWarna.latar : CiisWarna.kuningMuda,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
              side: BorderSide(color: _voucher == null ? CiisWarna.garis : CiisWarna.kuningMuda),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
              onTap: () => _pilihVoucher(p, paket),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Ikon.tiket, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_voucher == null ? 'Pakai voucher' : '${_voucher!.kode} dipakai', style: gaya(15, FontWeight.w800)),
                    ),
                    Text(
                      _voucher == null ? 'Masukkan kode' : 'Ganti',
                      style: gaya(
                        13.5,
                        FontWeight.w700,
                        warna: CiisWarna.teksKedua,
                      ).copyWith(decoration: _voucher == null ? null : TextDecoration.underline),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: CiisWarna.kuningMuda, borderRadius: BorderRadius.circular(CiisSudut.isian)),
            child: Row(
              children: [
                const Icon(Ikon.perisaiCentang, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Uangmu aman sampai foto diterima.', style: gaya(14, FontWeight.w700))),
                InkWell(
                  onTap: () => tampilAturanPembatalan(context),
                  child: Text('Aturan pembatalan', style: gaya(13, FontWeight.w800).copyWith(decoration: TextDecoration.underline)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Kartu extends StatelessWidget {
  const _Kartu({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: CiisWarna.garis),
      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
    ),
    child: child,
  );
}

class _KotakJam extends StatelessWidget {
  const _KotakJam({required this.mulai, required this.lama, required this.terpilih, required this.onTap});
  final String mulai;
  final int lama;
  final bool terpilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final j = int.parse(mulai.substring(0, 2)) + lama;
    final selesai = '${j.toString().padLeft(2, '0')}.${mulai.substring(3, 5)}';
    return Material(
      color: terpilih ? CiisWarna.kuningMuda : CiisWarna.latar,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CiisSudut.isian),
        side: BorderSide(color: terpilih ? CiisWarna.kuning : CiisWarna.garis, width: terpilih ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(CiisSudut.isian),
        onTap: onTap,
        child: Semantics(
          selected: terpilih,
          label: 'Jam ${jam(mulai)} sampai $selesai',
          excludeSemantics: true,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(jam(mulai), style: gaya(15, FontWeight.w900)),
              Text('sampai $selesai', style: gaya(10.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lembar Aturan pembatalan (C043), dari ALUR 6.4.
void tampilAturanPembatalan(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) {
    Widget baris(IconData ikon, Color latar, Color warna, String kapan, String judul, String isi) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: latar, shape: BoxShape.circle),
            child: Icon(ikon, size: 18, color: warna),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kapan, style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                Text(judul, style: gaya(15.5, FontWeight.w800)),
                Text(isi, style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
              ],
            ),
          ),
        ],
      ),
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const KepalaLembar('Aturan pembatalan'),
          Padding(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.md),
            child: Column(
              children: [
                baris(
                  Ikon.centang,
                  CiisWarna.hijauMuda,
                  CiisWarna.hijau,
                  '7 hari atau lebih sebelum sesi',
                  'Uang kembali penuh',
                  'Dipotong Rp5.000 untuk biaya kirim refund.',
                ),
                const Divider(),
                baris(
                  Ikon.setengah,
                  CiisWarna.kuningMuda,
                  CiisWarna.teksUtama,
                  '2 sampai 6 hari sebelum sesi',
                  'Kembali 50%',
                  'Dipotong Rp5.000. Sisanya untuk fotografer.',
                ),
                const Divider(),
                baris(
                  Ikon.silang,
                  CiisWarna.merahMuda,
                  CiisWarna.merah,
                  'Sehari sebelum atau hari sesi',
                  'Tidak kembali',
                  'Uang ke fotografer.',
                ),
                const SizedBox(height: 8),
                const KotakInfoKecil('Fotografer yang membatalkan? Uangmu kembali 100%.'),
              ],
            ),
          ),
        ],
      ),
    );
  },
);

class KotakInfoKecil extends StatelessWidget {
  const KotakInfoKecil(this.teks, {super.key, this.ikon = Ikon.perisaiCentang});
  final String teks;
  final IconData ikon;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.isian)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(ikon, size: 16, color: CiisWarna.teksKedua),
        const SizedBox(width: 8),
        Expanded(
          child: Text(teks, style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
        ),
      ],
    ),
  );
}

/// Lembar Pilih voucher (C180): voucher fotografer ini, yang tidak bisa dipakai tampil pudar, atau kode lain.
class _LembarVoucher extends ConsumerStatefulWidget {
  const _LembarVoucher({required this.idFotografer, required this.namaFotografer, required this.idPaket, this.terpilih});
  final int idFotografer;
  final String namaFotografer;
  final int idPaket;
  final String? terpilih;
  @override
  ConsumerState<_LembarVoucher> createState() => _LembarVoucherState();
}

class _LembarVoucherState extends ConsumerState<_LembarVoucher> {
  late String? _pilih = widget.terpilih;
  final _kode = TextEditingController();
  String? _salah;
  bool _memproses = false;
  late final Future<List<PilihanVoucher>> _daftar = ref.read(repoPesanProvider).voucher(widget.idFotografer, widget.idPaket);

  @override
  void dispose() {
    _kode.dispose();
    super.dispose();
  }

  Future<void> _cek() async {
    if (_kode.text.trim().isEmpty) return setState(() => _salah = 'Masukkan kode voucher.');
    setState(() {
      _memproses = true;
      _salah = null;
    });
    try {
      final v = await ref.read(repoPesanProvider).cekVoucher(widget.idFotografer, widget.idPaket, _kode.text.trim());
      // Kode lain berlaku: potongannya tetap untuk paket ini, dicek ulang server saat Ringkasan.
      if (mounted) Navigator.pop(context, (kode: v.kode, label: v.label, potongan: (int _) => v.potongan));
    } on GalatApi catch (g) {
      setState(() => _salah = g.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FutureBuilder(
        future: _daftar,
        builder: (context, snap) {
          final daftar = snap.data ?? const <PilihanVoucher>[];
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const KepalaLembar('Pilih voucher'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Voucher dari fotografer, hanya berlaku untuk pesanan ke fotografer itu.',
                      style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                    ),
                    const SizedBox(height: 16),
                    if (snap.connectionState != ConnectionState.done)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (daftar.isEmpty)
                      Text(
                        'Belum ada voucher dari ${widget.namaFotografer}.',
                        style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                      )
                    else ...[
                      Text('Bisa dipakai untuk ${widget.namaFotografer}', style: gaya(12.5, FontWeight.w700, warna: CiisWarna.teksKedua)),
                      const SizedBox(height: 8),
                      for (final v in daftar) ...[
                        Opacity(
                          opacity: v.bisaDipakai ? 1 : 0.45,
                          child: Material(
                            color: CiisWarna.latar,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(CiisSudut.isian),
                              side: BorderSide(
                                color: _pilih == v.kode ? CiisWarna.tinta : CiisWarna.garis,
                                width: _pilih == v.kode ? 2 : 1,
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(CiisSudut.isian),
                              onTap: v.bisaDipakai
                                  ? () => setState(() => _pilih = v.kode)
                                  : () => tampilPesan(context, v.alasan ?? 'Voucher ini tidak berlaku.'),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(color: CiisWarna.kuningMuda, borderRadius: BorderRadius.circular(10)),
                                      child: const Icon(Ikon.tiket, size: 18),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(v.label, style: gaya(15, FontWeight.w800)),
                                          Text(
                                            v.bisaDipakai
                                                ? [v.kode, if (v.minimal > 0) 'minimal ${rupiah(v.minimal)}'].join(' · ')
                                                : '${v.kode} · ${v.alasan}',
                                            style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (v.bisaDipakai) Icon(_pilih == v.kode ? Ikon.centangLingkaran : Ikon.lingkaran, size: 22),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                    const SizedBox(height: 8),
                    Text('Punya kode lain?', style: gaya(13.5, FontWeight.w800)),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _kode,
                            textCapitalization: TextCapitalization.characters,
                            onChanged: (_) => _salah == null ? null : setState(() => _salah = null),
                            decoration: InputDecoration(hintText: 'Masukkan kode', errorText: _salah, errorMaxLines: 2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _memproses ? null : _cek,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(72, 58),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CiisSudut.isian)),
                          ),
                          child: const Text('Cek'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _pilih == null
                          ? null
                          : () {
                              final v = daftar.firstWhere((x) => x.kode == _pilih);
                              Navigator.pop(context, (kode: v.kode, label: v.label, potongan: v.potongan));
                            },
                      child: const Text('Pakai voucher'),
                    ),
                    if (widget.terpilih != null)
                      TextButton(
                        onPressed: () => Navigator.pop(context, (kode: '', label: '', potongan: (int _) => 0)),
                        child: const Center(child: Text('Lepas voucher')),
                      ),
                    const SizedBox(height: CiisJarak.md),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
