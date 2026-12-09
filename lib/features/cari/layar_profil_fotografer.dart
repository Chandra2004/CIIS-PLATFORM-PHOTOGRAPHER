import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/tema.dart';
import '../../core/format.dart';
import '../../ui/ikon.dart';
import 'kalender.dart';
import '../pesan/layar_isi_pesanan.dart';
import 'model_cari.dart';
import 'repo_cari.dart';
import 'widget_cari.dart';

/// Profil fotografer (C033 Portofolio, C035 Paket, C036 Ulasan, C198 memuat).
class LayarProfilFotografer extends ConsumerStatefulWidget {
  const LayarProfilFotografer({super.key, required this.slug});
  final String slug;
  @override
  ConsumerState<LayarProfilFotografer> createState() => _LayarProfilFotograferState();
}

class _LayarProfilFotograferState extends ConsumerState<LayarProfilFotografer> {
  int _tab = 0;
  final _gulir = ScrollController();
  bool _lewatFoto = false;

  @override
  void initState() {
    super.initState();
    // Setelah foto atas lewat, status bar diberi latar putih supaya jam dan baterai tidak menimpa isi.
    _gulir.addListener(() {
      final lewat = _gulir.offset > 230;
      if (lewat != _lewatFoto) setState(() => _lewatFoto = lewat);
    });
  }

  @override
  void dispose() {
    _gulir.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profil = ref.watch(profilProvider(widget.slug));
    return Scaffold(
      body: profil.when(
        loading: () => const Berdenyut(child: _ProfilMemuat()),
        error: (e, _) => SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(onPressed: () => context.pop(), icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali'),
              ),
              Expanded(child: keadaanGagal(e, () => ref.invalidate(profilProvider(widget.slug)))),
            ],
          ),
        ),
        data: (p) => Stack(
          children: [
            CustomScrollView(
              controller: _gulir,
              slivers: [
                SliverToBoxAdapter(child: _KepalaFoto(p)),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 0),
                  sliver: SliverToBoxAdapter(child: _Identitas(p)),
                ),
                SliverToBoxAdapter(
                  child: _Tab(tab: _tab, onPilih: (i) => setState(() => _tab = i)),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, CiisJarak.xl),
                  sliver: SliverToBoxAdapter(
                    child: switch (_tab) {
                      0 => _TabPortofolio(p),
                      1 => _TabPaket(p),
                      _ => _TabUlasan(p, slug: widget.slug),
                    },
                  ),
                ),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: CiisGerak.pudar,
                  height: MediaQuery.paddingOf(context).top,
                  color: _lewatFoto ? CiisWarna.latar : Colors.transparent,
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: profil.value == null ? null : _BilahPesan(p: profil.value!),
    );
  }
}

/// Bilah bawah profil: harga mulai di kiri, Tanya, dan Pilih paket (desain Profil 6 Des). Tanya dan pesan butuh akun.
class _BilahPesan extends ConsumerWidget {
  const _BilahPesan({required this.p});
  final ProfilFotografer p;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DecoratedBox(
    decoration: const BoxDecoration(
      color: CiisWarna.latar,
      border: Border(top: BorderSide(color: CiisWarna.garis)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 12, CiisJarak.tepiLayar, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(p.kartu.labelHarga, style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(rupiah(p.kartu.harga), style: gaya(19, FontWeight.w900)),
                ],
              ),
            ),
            IconButton.outlined(
              onPressed: () {
                if (pastikanMasuk(context, ref, 'bertanya ke fotografer')) {
                  tampilPesan(context, 'Chat dengan fotografer segera tersedia.');
                }
              },
              icon: const Icon(Ikon.tanya, size: 21),
              tooltip: 'Tanya',
              style: IconButton.styleFrom(side: const BorderSide(color: CiisWarna.garis), fixedSize: const Size(56, 56)),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => pesanSekarang(context, ref, p),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56), padding: const EdgeInsets.symmetric(horizontal: 28)),
              child: const Text('Pilih paket'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Pesan sekarang: pilih paket dulu (langsung kalau hanya satu), lalu formulir pesanan.
Future<void> pesanSekarang(BuildContext context, WidgetRef ref, ProfilFotografer p, {Paket? paket}) async {
  if (!pastikanMasuk(context, ref, 'memesan fotografer')) return;
  final semua = p.semuaPaket;
  final pilih = paket ?? (semua.length == 1 ? semua.first : await pilihPaket(context, p));
  if (pilih == null || !context.mounted) return;
  // Tanggal yang dipilih di Hasil langsung terisi di kalender (ALUR 3.6 langkah 2).
  final t = ref.read(filterCariProvider).tanggal;
  final tanggal = t != null && !t.isBefore(DateUtils.dateOnly(DateTime.now())) ? '&tanggal=${tanggalApi(t)}' : '';
  context.push('/pesan/isi/${p.kartu.slug}?paket=${pilih.id}$tanggal');
}

/// Lihat jadwal kosong (C037), lalu langsung ke form pesanan dengan tanggal yang dipilih.
Future<void> lihatJadwalLaluPesan(BuildContext context, WidgetRef ref, ProfilFotografer p) async {
  final t = await lihatJadwalKosong(context, slug: p.kartu.slug, namaDepan: p.namaDepan);
  if (t == null || !context.mounted || !pastikanMasuk(context, ref, 'memesan fotografer')) return;
  context.push('/pesan/isi/${p.kartu.slug}?tanggal=${tanggalApi(t)}');
}

class _KepalaFoto extends ConsumerStatefulWidget {
  const _KepalaFoto(this.p);
  final ProfilFotografer p;
  @override
  ConsumerState<_KepalaFoto> createState() => _KepalaFotoState();
}

class _KepalaFotoState extends ConsumerState<_KepalaFoto> {
  int _hal = 0;

  @override
  Widget build(BuildContext context) {
    final foto = widget.p.fotoSampul.isEmpty ? <String?>[widget.p.kartu.sampul] : widget.p.fotoSampul;
    // Geser di atas dibatasi 24 foto oleh server; jumlahnya tetap total semua album, sama dengan Semua foto.
    final total = widget.p.album.fold<int>(0, (n, a) => n + a.foto.length);
    final atas = MediaQuery.paddingOf(context).top;
    Widget tombol(IconData ikon, String label, VoidCallback onTap) => Material(
      color: CiisWarna.latar,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 44, height: 44, child: Icon(ikon, size: 20, semanticLabel: label)),
      ),
    );
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(CiisSudut.lembar)),
      child: SizedBox(
        height: 250 + atas,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              itemCount: foto.length,
              onPageChanged: (i) => setState(() => _hal = i),
              itemBuilder: (_, i) => GestureDetector(
                // Ketuk foto membuka grid Semua foto dulu (C196), baru layar penuh.
                onTap: () => context.push('/fotografer/${widget.p.kartu.slug}/foto'),
                child: FotoJaringan(foto[i]),
              ),
            ),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0x5517171C), Color(0x0017171C)],
                    begin: Alignment.topCenter,
                    end: Alignment(0, -0.2),
                  ),
                ),
              ),
            ),
            Positioned(left: 16, top: atas + 10, child: tombol(Ikon.panahKiri, 'Kembali', () => context.pop())),
            Positioned(
              right: 16,
              top: atas + 10,
              child: Row(
                children: [
                  TombolHati(widget.p.kartu, ukuran: 44),
                  const SizedBox(width: 8),
                  tombol(
                    Ikon.bagikan,
                    'Bagikan',
                    () => SharePlus.instance.share(ShareParams(text: '${widget.p.kartu.nama} di Ciis: ${widget.p.linkBagikan}')),
                  ),
                ],
              ),
            ),
            if (foto.length > 1)
              Positioned(
                right: 16,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xB317171C), borderRadius: BorderRadius.circular(CiisSudut.penuh)),
                  child: Text('${_hal + 1} / ${total > foto.length ? total : foto.length} foto', style: gaya(12, FontWeight.w800, warna: CiisWarna.diAtasTinta)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Identitas extends StatelessWidget {
  const _Identitas(this.p);
  final ProfilFotografer p;

  @override
  Widget build(BuildContext context) {
    final k = p.kartu;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Harga pindah ke bilah bawah; tanda terverifikasi sudah ada di samping nama.
        NamaTerverifikasi(k.nama, ukuran: 24, judul: true, baris: 3),
        const SizedBox(height: 8),
        // Satu lencana saja: Berpengalaman, kalau tidak ada Instant booking.
        if (k.berpengalaman)
          const LabelKecil('Berpengalaman', Ikon.medali, kuning: true)
        else if (k.instan)
          const LabelKecil('Instant booking', Ikon.kilat),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Ikon.bintang, size: 16, color: CiisWarna.kuningTua),
                const SizedBox(width: 4),
                Text(k.jumlahUlasan == 0 ? 'Belum ada ulasan' : angkaKoma(k.rating), style: gaya(14, FontWeight.w800)),
                if (k.jumlahUlasan > 0) Text(' (${k.jumlahUlasan} ulasan)', style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua)),
              ],
            ),
            if (k.jarakKm != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Ikon.arah, size: 15),
                  const SizedBox(width: 4),
                  Text('±${k.jarakKm} km', style: gaya(14, FontWeight.w800)),
                ],
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Ikon.kamera, size: 15),
                const SizedBox(width: 4),
                Text('${p.jumlahSesi} sesi', style: gaya(14, FontWeight.w800)),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.onPilih});
  final int tab;
  final ValueChanged<int> onPilih;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 0),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: CiisWarna.garis)),
      ),
      child: Row(
        children: [
          for (final (i, label) in const ['Portofolio', 'Paket', 'Ulasan'].indexed)
            Padding(
              padding: const EdgeInsets.only(right: 24),
              child: InkWell(
                onTap: () => onPilih(i),
                child: Semantics(
                  selected: tab == i,
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 8, top: 4),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: tab == i ? CiisWarna.kuning : Colors.transparent, width: 3)),
                    ),
                    child: Text(
                      label,
                      style: gaya(
                        15.5,
                        tab == i ? FontWeight.w800 : FontWeight.w600,
                        warna: tab == i ? CiisWarna.teksUtama : CiisWarna.teksKedua,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _TabPortofolio extends ConsumerWidget {
  const _TabPortofolio(this.p);
  final ProfilFotografer p;

  IconData _ikonAlat(String jenis) => switch (jenis) {
    'kamera' => Ikon.kamera,
    'lensa' => Ikon.apertur,
    'flash' => Ikon.kilatGaris,
    _ => Ikon.baterai,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (p.bio != null) _Bio(p.bio!),
      const SizedBox(height: 8),
      Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          if (p.pengalamanTahun > 0) _Label('${p.pengalamanTahun} tahun pengalaman'),
          for (final g in (p.gaya ?? '').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty))
            _Label('${g[0].toUpperCase()}${g.substring(1)}'),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(child: Text('Album', style: gaya(16, FontWeight.w900))),
          Text('${p.album.length} acara', style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
        ],
      ),
      const SizedBox(height: 8),
      if (p.album.isEmpty)
        Text('Belum ada album.', style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua))
      else
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.78,
          children: [
            for (final a in p.album)
              InkWell(
                onTap: () => context.push('/fotografer/${p.kartu.slug}/album/${a.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: FotoJaringan(a.sampul, radius: 14)),
                    const SizedBox(height: 4),
                    Text(a.judul, style: gaya(12.5, FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${a.foto.length} foto', style: gaya(11.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  ],
                ),
              ),
          ],
        ),
      if (p.alat.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('Peralatan', style: gaya(16, FontWeight.w900)),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, a) in p.alat.take(4).indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: CiisWarna.garis),
                      borderRadius: BorderRadius.circular(CiisSudut.isian),
                    ),
                    child: Column(
                      children: [
                        Icon(_ikonAlat(a.jenis), size: 20),
                        const SizedBox(height: 8),
                        Text(
                          '${a.jenis[0].toUpperCase()}${a.jenis.substring(1)}',
                          style: gaya(11.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                        ),
                        Text(
                          a.nama,
                          style: gaya(12.5, FontWeight.w800),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: () => lihatJadwalLaluPesan(context, ref, p),
        icon: const Icon(Ikon.kalender, size: 18),
        label: const Text('Lihat jadwal kosong'),
      ),
    ],
  );
}

/// Bio dipotong 2 baris dengan "Selengkapnya".
class _Bio extends StatefulWidget {
  const _Bio(this.isi);
  final String isi;
  @override
  State<_Bio> createState() => _BioState();
}

class _BioState extends State<_Bio> {
  bool _buka = false;

  @override
  Widget build(BuildContext context) {
    final gayaBio = gaya(15, FontWeight.w500, tinggi: 1.5);
    return LayoutBuilder(
      builder: (context, batas) {
        final ukur = TextPainter(text: TextSpan(text: widget.isi, style: gayaBio), maxLines: 2, textDirection: TextDirection.ltr)
          ..layout(maxWidth: batas.maxWidth);
        final panjang = ukur.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.isi, style: gayaBio, maxLines: _buka ? null : 2, overflow: _buka ? null : TextOverflow.ellipsis),
            if (panjang)
              InkWell(
                onTap: () => setState(() => _buka = !_buka),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    _buka ? 'Tutup' : 'Selengkapnya',
                    style: gaya(14, FontWeight.w800).copyWith(decoration: TextDecoration.underline),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.teks);
  final String teks;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    decoration: BoxDecoration(
      border: Border.all(color: CiisWarna.garis),
      borderRadius: BorderRadius.circular(CiisSudut.penuh),
    ),
    child: Text(teks, style: gaya(13, FontWeight.w700)),
  );
}

/// Tab Paket (C035): paket per kategori dengan harga tetap. Pilih langsung membuka formulir pesanan.
class _TabPaket extends ConsumerWidget {
  const _TabPaket(this.p);
  final ProfilFotografer p;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (p.paket.isEmpty)
        const KeadaanLayar(ikon: Ikon.kamera, judul: 'Belum ada paket', isi: 'Fotografer ini belum punya paket aktif.'),
      for (final g in p.paket) ...[
        const SizedBox(height: 16),
        Text(g.kategori, style: gaya(15.5, FontWeight.w800)),
        for (final x in g.paket) ...[
          const SizedBox(height: 8),
          KartuPaket(
            paket: x,
            onTap: () => pesanSekarang(context, ref, p, paket: x),
            aksi: Text('Pilih', style: gaya(13.5, FontWeight.w800).copyWith(decoration: TextDecoration.underline)),
          ),
        ],
      ],
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.isian)),
        child: Row(
          children: [
            const Icon(Ikon.catatan, size: 16, color: CiisWarna.teksKedua),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Harga tetap, tidak dihitung per orang. Termasuk semua foto mentah dan transport.',
                style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _TabUlasan extends ConsumerStatefulWidget {
  const _TabUlasan(this.p, {required this.slug});
  final ProfilFotografer p;
  final String slug;
  @override
  ConsumerState<_TabUlasan> createState() => _TabUlasanState();
}

class _TabUlasanState extends ConsumerState<_TabUlasan> {
  /// Filter bintang (C036); null berarti Semua.
  int? _bintang;

  /// Filter "Dengan foto"; bisa digabung dengan filter bintang.
  bool _denganFoto = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final slug = widget.slug;
    final kunci = (slug: slug, bintang: _bintang, denganFoto: _denganFoto);
    final ulasan = ref.watch(ulasanProvider(kunci));
    final total = p.sebaranRating.values.fold(0, (a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.kartu.jumlahUlasan == 0 ? '-' : angkaKoma(p.kartu.rating), style: ciisAngkaBesar.copyWith(fontSize: 44)),
                Text('${p.kartu.jumlahUlasan} ulasan', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
              ],
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                children: [
                  for (final b in [5, 4, 3, 2, 1])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 14,
                            child: Text('$b', style: gaya(12, FontWeight.w700, warna: CiisWarna.teksKedua)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: total == 0 ? 0 : (p.sebaranRating[b] ?? 0) / total,
                                minHeight: 6,
                                backgroundColor: CiisWarna.permukaanRedup,
                                color: CiisWarna.kuningTua,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (p.kartu.jumlahUlasan > 0)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChipPil(
                  label: 'Semua',
                  kecil: true,
                  terpilih: _bintang == null && !_denganFoto,
                  onTap: () => setState(() {
                    _bintang = null;
                    _denganFoto = false;
                  }),
                ),
                if (p.jumlahUlasanFoto > 0) ...[
                  const SizedBox(width: 8),
                  ChipPil(
                    label: 'Dengan foto (${p.jumlahUlasanFoto})',
                    ikon: Ikon.foto,
                    kecil: true,
                    terpilih: _denganFoto,
                    onTap: () => setState(() => _denganFoto = !_denganFoto),
                  ),
                ],
                for (final b in [5, 4, 3, 2, 1])
                  if ((p.sebaranRating[b] ?? 0) > 0) ...[
                    const SizedBox(width: 8),
                    ChipPil(label: '$b ★', kecil: true, terpilih: _bintang == b, onTap: () => setState(() => _bintang = b)),
                  ],
              ],
            ),
          ),
        const SizedBox(height: 8),
        ...ulasan.when(
          loading: () => [const KerangkaDaftar(jumlah: 2, padding: EdgeInsets.symmetric(vertical: 16))],
          error: (e, _) => [
            TextButton(onPressed: () => ref.invalidate(ulasanProvider(kunci)), child: const Text('Gagal memuat ulasan. Coba lagi')),
          ],
          data: (daftar) => daftar.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text('Belum ada ulasan.', style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  ),
                ]
              : [for (final u in daftar) _BarisUlasan(u, namaFotografer: p.kartu.nama)],
        ),
      ],
    );
  }
}

class _BarisUlasan extends StatelessWidget {
  const _BarisUlasan(this.u, {required this.namaFotografer});
  final Ulasan u;
  final String namaFotografer;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: CiisWarna.garis)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: CiisWarna.kuningMuda,
              child: Text(u.nama.substring(0, 1).toUpperCase(), style: gaya(14, FontWeight.w900)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(u.nama, style: gaya(14.5, FontWeight.w800)),
                  Text(
                    [?u.paket, if (u.tanggalSesi != null) bulanTahunPendek(u.tanggalSesi!)].join(', '),
                    style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                  ),
                ],
              ),
            ),
            Semantics(
              label: '${u.rating} dari 5 bintang',
              excludeSemantics: true,
              child: Row(children: [for (var i = 0; i < u.rating; i++) const Icon(Ikon.bintang, size: 14, color: CiisWarna.kuningTua)]),
            ),
          ],
        ),
        if (u.isi != null) ...[const SizedBox(height: 8), Text(u.isi!, style: gaya(14.5, FontWeight.w500, tinggi: 1.5))],
        if (u.foto.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, f) in u.foto.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                    onTap: () => context.push('/foto', extra: (foto: u.foto, mulai: i)),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                      child: Image.network(f, width: 72, height: 72, fit: BoxFit.cover, semanticLabel: 'Foto dari ${u.nama}'),
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (u.balasan != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.isian)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Balasan $namaFotografer', style: gaya(12.5, FontWeight.w800)),
                const SizedBox(height: 4),
                Text(u.balasan!, style: gaya(13.5, FontWeight.w600)),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// Kerangka profil (C198).
class _ProfilMemuat extends StatelessWidget {
  const _ProfilMemuat();
  @override
  Widget build(BuildContext context) => ListView(
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    children: [
      Kerangka(tinggi: 250 + MediaQuery.paddingOf(context).top, radius: 0),
      const Padding(
        padding: EdgeInsets.all(CiisJarak.tepiLayar),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Kerangka(lebar: 220, tinggi: 24),
            SizedBox(height: 8),
            Kerangka(lebar: 260, tinggi: 22, radius: 11),
            SizedBox(height: 16),
            Kerangka(lebar: 200, tinggi: 14),
            SizedBox(height: 24),
            Kerangka(tinggi: 14),
            SizedBox(height: 8),
            Kerangka(lebar: 240, tinggi: 14),
            SizedBox(height: 16),
            Kerangka(tinggi: 110, radius: 14),
          ],
        ),
      ),
    ],
  );
}

/// Album portofolio (C121): satu foto lebar lalu dua foto sejajar, bergantian.
class LayarAlbum extends ConsumerWidget {
  const LayarAlbum({super.key, required this.slug, required this.albumId});
  final String slug;
  final int albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profil = ref.watch(profilProvider(slug));
    final p = profil.value;
    final a = p?.album.where((x) => x.id == albumId).firstOrNull;
    if (p == null || a == null) {
      return Scaffold(
        appBar: AppBar(),
        body: profil.isLoading
            ? const Center(child: CircularProgressIndicator())
            : const KeadaanLayar(ikon: Ikon.foto, judul: 'Album tidak ditemukan', isi: 'Album ini sudah dihapus fotografer.'),
      );
    }
    final baris = <List<int>>[];
    for (var i = 0; i < a.foto.length;) {
      if (baris.length % 2 == 0) {
        baris.add([i]);
        i++;
      } else {
        baris.add([i, if (i + 1 < a.foto.length) i + 1]);
        i += 2;
      }
    }
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali'),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a.judul, style: gaya(17, FontWeight.w900)),
            Text([?a.kategori, '${a.foto.length} foto'].join(', '), style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => SharePlus.instance.share(ShareParams(text: '${a.judul} oleh ${p.kartu.nama}: ${p.linkBagikan}')),
            icon: const Icon(Ikon.bagikan, size: 20),
            tooltip: 'Bagikan',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 4, CiisJarak.tepiLayar, CiisJarak.lg),
        children: [
          if (a.lokasi != null || a.bulan != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                [?a.lokasi, if (a.bulan != null) '${namaBulan(a.bulan!.month)} ${a.bulan!.year}'].join(', '),
                style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua),
              ),
            ),
          for (final b in baris)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  for (final (j, i) in b.indexed) ...[
                    if (j > 0) const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => context.push('/foto', extra: (foto: a.foto, mulai: i)),
                        child: AspectRatio(aspectRatio: b.length == 1 ? 1.5 : 1, child: FotoJaringan(a.foto[i], radius: 14)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: CiisWarna.garis)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.kartu.namaPendek, style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                      Text(rupiah(p.kartu.harga), style: gaya(16, FontWeight.w900)),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => pesanSekarang(context, ref, p),
                  style: FilledButton.styleFrom(minimumSize: const Size(160, 52)),
                  child: const Text('Pesan sekarang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Foto layar penuh (C034): geser antarfoto, cubit untuk memperbesar.
class LayarFotoPenuh extends StatefulWidget {
  const LayarFotoPenuh({super.key, required this.foto, this.mulai = 0});
  final List<String> foto;
  final int mulai;
  @override
  State<LayarFotoPenuh> createState() => _LayarFotoPenuhState();
}

class _LayarFotoPenuhState extends State<LayarFotoPenuh> {
  late int _hal = widget.mulai;
  late final _kontrol = PageController(initialPage: widget.mulai);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: CiisWarna.tinta,
    appBar: AppBar(
      backgroundColor: CiisWarna.tinta,
      foregroundColor: CiisWarna.diAtasTinta,
      leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Ikon.silang), tooltip: 'Tutup'),
      title: Text('${_hal + 1} / ${widget.foto.length}', style: gaya(15, FontWeight.w800, warna: CiisWarna.diAtasTinta)),
    ),
    body: PageView.builder(
      controller: _kontrol,
      itemCount: widget.foto.length,
      onPageChanged: (i) => setState(() => _hal = i),
      itemBuilder: (_, i) => InteractiveViewer(
        child: Center(child: FotoJaringan(widget.foto[i], fit: BoxFit.contain)),
      ),
    ),
  );
}

/// Semua foto fotografer dalam grid 3 kolom dengan filter kategori (C196). Ketuk foto: layar penuh.
class LayarSemuaFoto extends ConsumerStatefulWidget {
  const LayarSemuaFoto({super.key, required this.slug});
  final String slug;
  @override
  ConsumerState<LayarSemuaFoto> createState() => _LayarSemuaFotoState();
}

class _LayarSemuaFotoState extends ConsumerState<LayarSemuaFoto> {
  String? _kategori;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profilProvider(widget.slug)).value;
    if (p == null) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator(color: CiisWarna.tinta)));
    final semua = [for (final a in p.album) for (final f in a.foto) (kategori: a.kategori?.split(' & ').first ?? 'Lainnya', foto: f)];
    final kategori = <String, int>{};
    for (final x in semua) {
      kategori[x.kategori] = (kategori[x.kategori] ?? 0) + 1;
    }
    final tampil = [for (final x in semua) if (_kategori == null || x.kategori == _kategori) x.foto];
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Semua foto', style: gaya(17, FontWeight.w900)),
            Text('${p.kartu.nama}, ${semua.length} foto', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
          ],
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
              children: [
                ChipPil(label: 'Semua (${semua.length})', kecil: true, terpilih: _kategori == null, onTap: () => setState(() => _kategori = null)),
                for (final e in kategori.entries) ...[
                  const SizedBox(width: 8),
                  ChipPil(label: '${e.key} (${e.value})', kecil: true, terpilih: _kategori == e.key, onTap: () => setState(() => _kategori = e.key)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 4, crossAxisSpacing: 4),
              itemCount: tampil.length,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => context.push('/foto', extra: (foto: tampil, mulai: i)),
                child: FotoJaringan(tampil[i], radius: 8),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BilahPesan(p: p),
    );
  }
}
