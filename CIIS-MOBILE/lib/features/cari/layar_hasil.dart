import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/galat.dart';
import '../../core/format.dart';
import '../../core/lokasi.dart';
import '../../ui/ikon.dart';
import '../auth/sesi.dart';
import 'kalender.dart';
import 'layar_cari.dart';
import 'layar_peta_hasil.dart';
import 'model_cari.dart';
import 'repo_cari.dart';
import 'widget_cari.dart';

/// Hasil pencarian (C027), kosong (C030), gagal (C031), memuat (C199), dan Mungkin maksudmu (C190).
class LayarHasil extends ConsumerWidget {
  const LayarHasil({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(filterCariProvider);
    if (!f.lengkap) {
      return Scaffold(
        appBar: AppBar(),
        body: KeadaanLayar(
          ikon: Ikon.kalender,
          judul: 'Pilih kota dulu',
          isi: 'Yang tampil hanya fotografer di kota yang sudah dibuka.',
          tombol: 'Ubah pencarian',
          onTombol: () => context.pop(),
        ),
      );
    }
    final hasil = ref.watch(hasilCariProvider(f));
    void ganti(FilterCari baru) => ref.read(filterCariProvider.notifier).ganti(baru);

    Future<void> ubahTanggal() async {
      final t = await pilihTanggal(context, awal: f.tanggal, bolehFleksibel: true);
      if (t == tanggalFleksibel) {
        ganti(f.salin(fleksibel: true));
      } else if (t != null) {
        ganti(f.salin(tanggal: t));
      }
    }

    Future<void> ubahKota() async {
      final k = await pilihKota(context);
      if (k != null) ganti(f.salin(kotaId: k.id, kotaNama: k.nama));
    }

    // Kabari saya: disimpan di server; notifikasinya dikirim setelah push dipasang (Tahap 2).
    Future<void> kabari() async {
      if (ref.read(sesiProvider).status != StatusSesi.masuk) {
        context.push('/masuk');
        return;
      }
      try {
        await ref.read(repoCariProvider).kabari(f);
        if (context.mounted) tampilPesan(context, 'Kami kabari lewat notifikasi kalau ada yang kosong.');
      } on GalatApi catch (g) {
        if (context.mounted) tampilPesan(context, g.pesan);
      }
    }

    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: (hasil.value?.kartu.isNotEmpty ?? false)
          ? TombolPetaDaftar(peta: true, onTap: () => context.push('/hasil/peta'))
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, 0),
              child: Row(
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
                    child: InkWell(
                      onTap: () => context.pop(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasil.value?.judul ?? 'Mencari fotografer',
                            style: gaya(17, FontWeight.w900),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(f.tanggal == null ? 'Tanggal fleksibel' : tanggalPanjang(f.tanggal!), style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                        ],
                      ),
                    ),
                  ),
                  Badge(
                    isLabelVisible: f.jumlahFilter > 0,
                    label: Text('${f.jumlahFilter}'),
                    backgroundColor: CiisWarna.tinta,
                    child: IconButton.outlined(
                      onPressed: () => _bukaFilter(context, ref),
                      icon: const Icon(Ikon.filter, size: 20),
                      tooltip: 'Filter',
                      style: IconButton.styleFrom(
                        side: const BorderSide(color: CiisWarna.garis),
                        fixedSize: const Size(46, 46),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                children: [
                  ChipPil(label: f.kotaNama ?? 'Kota', ikon: Ikon.pin, ikonKanan: Ikon.caretBawah, kecil: true, onTap: ubahKota),
                  const SizedBox(width: 8),
                  ChipPil(
                    label: f.tanggal == null ? 'Tanggal fleksibel' : tanggalSedang(f.tanggal!),
                    ikon: Ikon.kalender,
                    ikonKanan: Ikon.caretBawah,
                    kecil: true,
                    terpilih: true,
                    onTap: ubahTanggal,
                  ),
                  const SizedBox(width: 8),
                  ChipPil(
                    label: f.urutan.label,
                    kecil: true,
                    terpilih: true,
                    ikonKanan: Ikon.caretBawah,
                    onTap: () => _bukaUrutan(context, ref),
                  ),
                  const SizedBox(width: 8),
                  ChipPil(
                    label: 'Instant booking',
                    ikon: Ikon.kilatGaris,
                    kecil: true,
                    terpilih: f.hanyaInstan,
                    onTap: () => ganti(f.salin(hanyaInstan: !f.hanyaInstan)),
                  ),
                  const SizedBox(width: 8),
                  ChipPil(label: 'Bandingkan', ikon: Ikon.semua, kecil: true, onTap: () => context.push('/bandingkan/pilih')),
                ],
              ),
            ),
            Expanded(
              child: hasil.when(
                skipLoadingOnReload: false,
                loading: () => const Berdenyut(child: _HasilMemuat()),
                error: (e, _) => keadaanGagal(e, () => ref.invalidate(hasilCariProvider(f))),
                data: (h) {
                  if (h.kartu.isEmpty) {
                    return KeadaanLayar(
                      ikon: Ikon.kalenderSilang,
                      judul: 'Belum ada fotografer kosong',
                      isi: f.jumlahFilter > 0
                          ? 'Coba longgarkan filter atau pilih tanggal lain.'
                          : 'Semua penuh di tanggal ini. Coba tanggal lain.',
                      tombol: 'Ubah tanggal',
                      onTombol: ubahTanggal,
                      // Tanpa filter: tawarkan Kabari saya untuk tanggal itu (layar C198).
                      tautan: f.jumlahFilter > 0 ? 'Hapus filter' : (f.tanggal != null ? 'Kabari saya kalau ada yang kosong' : 'Ubah pencarian'),
                      onTautan: f.jumlahFilter > 0 ? () => ganti(f.tanpaFilter()) : (f.tanggal != null ? kabari : () => context.pop()),
                    );
                  }
                  return RefreshIndicator(
                    color: CiisWarna.tinta,
                    onRefresh: () => ref.refresh(hasilCariProvider(f).future),
                    child: _DaftarHasil(
                      key: ObjectKey(h),
                      h: h,
                      f: f,
                      awal: [
                        if (h.dibetulkanDari != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8, top: 4),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: CiisWarna.permukaanHalus,
                              borderRadius: BorderRadius.circular(CiisSudut.isian),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(text: 'Menampilkan hasil untuk ', style: gaya(14, FontWeight.w600)),
                                      TextSpan(text: h.dibetulkanJadi, style: gaya(14, FontWeight.w900)),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                InkWell(
                                  onTap: () => ganti(f.salin(kata: () => h.dibetulkanDari, persis: true)),
                                  child: Text(
                                    'Cari "${h.dibetulkanDari}" saja',
                                    style: gaya(
                                      13.5,
                                      FontWeight.w700,
                                      warna: CiisWarna.teksKedua,
                                    ).copyWith(decoration: TextDecoration.underline),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                decoration: const BoxDecoration(color: CiisWarna.kuning, shape: BoxShape.circle),
                                child: const Icon(Ikon.centang, size: 13),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  f.tanggal == null
                                      ? '${h.total} fotografer di ${f.kotaNama ?? 'kotamu'}. Tanggal dipilih saat memesan.'
                                      : '${h.total} fotografer kosong di tanggal ini',
                                  style: gaya(15, FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (h.disorot.isNotEmpty) ...[
                          for (final k in h.disorot) ...[const SizedBox(height: 4), KartuHasil(k, disorot: true)],
                          Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 4),
                            child: Text('Semua fotografer', style: gaya(14, FontWeight.w800, warna: CiisWarna.teksKedua)),
                          ),
                        ],
                        for (final k in h.kartu) ...[const SizedBox(height: 8), KartuHasil(k)],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _bukaUrutan(BuildContext context, WidgetRef ref) => showModalBottomSheet<void>(
    context: context,
    builder: (c) {
      final f = ref.read(filterCariProvider);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const KepalaLembar('Urutkan'),
            for (final u in Urutan.values)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                title: Text(u.label, style: gaya(15.5, FontWeight.w800)),
                subtitle: u == Urutan.terdekat
                    ? Text('Dari lokasimu sekarang', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua))
                    : (u.keterangan == null ? null : Text(u.keterangan!, style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua))),
                trailing: f.urutan == u ? const Icon(Ikon.centangLingkaran, size: 24) : null,
                onTap: () async {
                  Navigator.pop(c);
                  // Terdekat butuh lokasi HP (izin lokasi opsional, ALUR 3.5); ditolak: urutan tidak berubah.
                  final titik = u == Urutan.terdekat && f.lat == null ? await lokasiSekarang() : null;
                  if (u == Urutan.terdekat && f.lat == null && titik == null) {
                    if (context.mounted) tampilPesan(context, 'Izinkan lokasi untuk mengurutkan dari yang terdekat.');
                    return;
                  }
                  ref.read(filterCariProvider.notifier).ganti(ref.read(filterCariProvider).salin(urutan: u, titik: titik));
                },
              ),
            const SizedBox(height: CiisJarak.md),
          ],
        ),
      );
    },
  );

  void _bukaFilter(BuildContext context, WidgetRef ref) {
    final h = ref.read(hasilCariProvider(ref.read(filterCariProvider))).value;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LembarFilter(min: h?.hargaTermurah, maks: h?.hargaTermahal),
    );
  }
}

/// Lembar Filter (C029): harga per jam, rating minimal, hanya instant booking. Tombol menampilkan jumlah hasil.
class _LembarFilter extends ConsumerStatefulWidget {
  const _LembarFilter({this.min, this.maks});
  final int? min;
  final int? maks;
  @override
  ConsumerState<_LembarFilter> createState() => _LembarFilterState();
}

class _LembarFilterState extends ConsumerState<_LembarFilter> {
  late FilterCari _f = ref.read(filterCariProvider);
  late final int _bawah = ((_f.hargaMin ?? widget.min ?? 0) ~/ 25000) * 25000;
  late final int _atas = (((widget.maks ?? _f.hargaMaks ?? 500000) + 24999) ~/ 25000) * 25000;
  late RangeValues _harga = RangeValues(
    (_f.hargaMin ?? _bawah).toDouble().clamp(_bawah.toDouble(), _atas.toDouble()),
    (_f.hargaMaks ?? _atas).toDouble().clamp(_bawah.toDouble(), _atas.toDouble()),
  );
  late final _isianMin = TextEditingController(text: _angka(_harga.start));
  late final _isianMaks = TextEditingController(text: _angka(_harga.end));

  static String _angka(double v) => rupiah(v.round()).replaceFirst('Rp', '');

  @override
  void dispose() {
    _isianMin.dispose();
    _isianMaks.dispose();
    super.dispose();
  }

  /// Slider digeser: isian ikut berubah.
  void _geser(RangeValues v) => setState(() {
    _harga = v;
    _isianMin.text = _angka(v.start);
    _isianMaks.text = _angka(v.end);
  });

  /// Harga dipakai sebagai filter (setelah slider dilepas atau isian selesai diketik).
  void _pakai(RangeValues v) => setState(
    () => _f = _f.salin(
      hargaMin: () => v.start.round() <= _bawah ? null : v.start.round(),
      hargaMaks: () => v.end.round() >= _atas ? null : v.end.round(),
    ),
  );

  /// Isian harga persis: dibulatkan ke kelipatan Rp25.000 dan dijaga tetap di dalam rentang.
  void _dariIsian() {
    double baca(TextEditingController c, double cadangan) {
      final n = int.tryParse(c.text.replaceAll(RegExp(r'[^0-9]'), ''));
      if (n == null) return cadangan;
      return ((n / 25000).round() * 25000).toDouble().clamp(_bawah.toDouble(), _atas.toDouble());
    }

    var a = baca(_isianMin, _harga.start), b = baca(_isianMaks, _harga.end);
    if (a > b) (a, b) = (b, a);
    final v = RangeValues(a, b);
    _geser(v);
    _pakai(v);
  }

  Widget _isianHarga(String label, TextEditingController c) => TextField(
    controller: c,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
    textInputAction: TextInputAction.done,
    onEditingComplete: () {
      _dariIsian();
      FocusScope.of(context).unfocus();
    },
    onTapOutside: (_) {
      _dariIsian();
      FocusScope.of(context).unfocus();
    },
    style: gaya(15, FontWeight.w800),
    decoration: InputDecoration(labelText: label, prefixText: 'Rp', isDense: true),
  );

  @override
  Widget build(BuildContext context) {
    final rentangAda = _atas > _bawah;
    final hitung = ref.watch(hasilCariProvider(_f));
    final jumlah = hitung.value?.total;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const KepalaLembar('Filter'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Harga per jam', style: gaya(14, FontWeight.w800)),
                  if (rentangAda) ...[
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: CiisWarna.tinta,
                        inactiveTrackColor: CiisWarna.garis,
                        thumbColor: CiisWarna.latar,
                        overlayColor: CiisWarna.kuningMuda,
                        trackHeight: 5,
                        rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 14, elevation: 1),
                        rangeTickMarkShape: const RoundRangeSliderTickMarkShape(tickMarkRadius: 0),
                        valueIndicatorColor: CiisWarna.tinta,
                        valueIndicatorTextStyle: gaya(13, FontWeight.w800, warna: CiisWarna.diAtasTinta),
                      ),
                      child: RangeSlider(
                        values: _harga,
                        min: _bawah.toDouble(),
                        max: _atas.toDouble(),
                        divisions: (_atas - _bawah) ~/ 25000,
                        labels: RangeLabels(rupiah(_harga.start.round()), rupiah(_harga.end.round())),
                        onChanged: _geser,
                        onChangeEnd: _pakai,
                      ),
                    ),
                    Row(
                      children: [
                        Text(rupiah(_bawah), style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                        const Spacer(),
                        Text(rupiah(_atas), style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _isianHarga('Minimal', _isianMin)),
                        const SizedBox(width: 16),
                        Expanded(child: _isianHarga('Maksimal', _isianMaks)),
                      ],
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        widget.min == null ? 'Belum ada harga untuk dibandingkan.' : 'Semua ${rupiah(widget.min!)} per jam.',
                        style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text('Rating minimal', style: gaya(14, FontWeight.w800)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in const [null, 4.0, 4.5, 4.8])
                        ChipPil(
                          label: r == null ? 'Semua' : '${angkaKoma(r)}+',
                          ikon: Ikon.bintang,
                          kecil: true,
                          terpilih: _f.ratingMin == r,
                          onTap: () => setState(() => _f = _f.salin(ratingMin: () => r)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _f.hanyaInstan,
                    onChanged: (v) => setState(() => _f = _f.salin(hanyaInstan: v)),
                    title: Text('Hanya instant booking', style: gaya(15, FontWeight.w800)),
                    subtitle: Text('Langsung terjadwal', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: OutlinedButton(
                          onPressed: () => setState(() {
                            _f = _f.tanpaFilter();
                            _harga = RangeValues(_bawah.toDouble(), _atas.toDouble());
                          }),
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: FilledButton(
                          onPressed: jumlah == 0
                              ? null
                              : () {
                                  ref.read(filterCariProvider.notifier).ganti(_f);
                                  Navigator.pop(context);
                                },
                          child: hitung.isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: CiisWarna.tinta),
                                )
                              : Text(jumlah == 0 ? 'Tidak ada hasil' : 'Lihat ${jumlah ?? ''} fotografer'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CiisJarak.md),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kerangka hasil pencarian (C199).
class _HasilMemuat extends StatelessWidget {
  const _HasilMemuat();

  @override
  Widget build(BuildContext context) => ListView(
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 0),
    children: [
      const Kerangka(lebar: 160, tinggi: 18),
      for (var i = 0; i < 2; i++) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border.all(color: CiisWarna.garis),
            borderRadius: BorderRadius.circular(CiisSudut.kartu),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kerangka(tinggi: 150, radius: 18),
              SizedBox(height: 16),
              Kerangka(lebar: 180, tinggi: 16),
              SizedBox(height: 8),
              Kerangka(lebar: 120, tinggi: 12),
              SizedBox(height: 8),
              Kerangka(lebar: 220, tinggi: 24, radius: 12),
            ],
          ),
        ),
      ],
    ],
  );
}

/// Daftar hasil dengan infinite scroll: halaman berikutnya diminta saat sisa guliran tinggal sedikit.
class _DaftarHasil extends ConsumerStatefulWidget {
  const _DaftarHasil({super.key, required this.h, required this.f, required this.awal});
  final HasilCari h;
  final FilterCari f;
  final List<Widget> awal;
  @override
  ConsumerState<_DaftarHasil> createState() => _DaftarHasilState();
}

class _DaftarHasilState extends ConsumerState<_DaftarHasil> {
  final _tambahan = <KartuFotografer>[];
  var _halaman = 1;
  var _memuat = false;
  var _gagal = false;

  bool get _adaLagi => _halaman < widget.h.halamanTerakhir;

  Future<void> _muatLagi() async {
    if (_memuat || !_adaLagi) return;
    setState(() {
      _memuat = true;
      _gagal = false;
    });
    try {
      final h = await ref.read(repoCariProvider).cari(widget.f, halaman: _halaman + 1);
      if (!mounted) return;
      setState(() {
        _halaman++;
        _tambahan.addAll(h.kartu);
      });
    } catch (_) {
      if (mounted) setState(() => _gagal = true);
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(
    onNotification: (n) {
      if (n.metrics.extentAfter < 600 && !_gagal) _muatLagi();
      return false;
    },
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 4, CiisJarak.tepiLayar, CiisJarak.xl),
      children: [
        ...widget.awal,
        for (final k in _tambahan) ...[const SizedBox(height: 8), KartuHasil(k)],
        if (_gagal)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: TextButton(onPressed: _muatLagi, child: const Text('Gagal memuat. Coba lagi')),
            ),
          )
        else if (_adaLagi)
          const KerangkaDaftar(jumlah: 2, padding: EdgeInsets.only(top: 16)),
      ],
    ),
  );
}
