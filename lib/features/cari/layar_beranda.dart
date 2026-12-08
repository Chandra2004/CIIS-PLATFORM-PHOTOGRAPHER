import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/tema.dart';
import '../../core/format.dart';
import '../../ui/ikon.dart';
import '../auth/sesi.dart';
import '../pengajuan/katalog.dart';
import '../kenal/tur.dart';
import 'model_cari.dart';
import 'repo_cari.dart';
import 'widget_cari.dart';
import '../pesan/layar_bayar.dart';

/// Kerangka aplikasi Ciis: menu bawah Beranda, Pesanan, Chat, Profil (ALUR 3).
class LayarUtamaCiis extends ConsumerStatefulWidget {
  const LayarUtamaCiis({super.key});
  @override
  ConsumerState<LayarUtamaCiis> createState() => _LayarUtamaCiisState();
}

class _LayarUtamaCiisState extends ConsumerState<LayarUtamaCiis> {
  int _tab = 0;
  final _kunciCari = GlobalKey();
  final _kunciTab = [GlobalKey(), GlobalKey(), GlobalKey(), GlobalKey()];

  @override
  void initState() {
    super.initState();
    // Tur singkat sekali, setelah akun aktif (ALUR 2.1 langkah 4). Tamu tidak mendapat tur.
    WidgetsBinding.instance.addPostFrameCallback((_) => _turKalauPerlu());
  }

  // Tur ditunda kalau Beranda sedang tertutup halaman lain (misalnya masuk dari Profil fotografer).
  bool _turTertunda = false;

  Future<void> _turKalauPerlu() async {
    if (!mounted || ref.read(sesiProvider).status != StatusSesi.masuk) return;
    final tampil = await tampilkanTurSekali(context, ref, [
      LangkahTur(_kunciCari, 'Cari fotografer di sini', 'Ketik kategori atau kota, lalu pilih tanggal acaramu.'),
      LangkahTur(_kunciTab[1], 'Pantau pesananmu', 'Status, jadwal, dan foto ada di Pesanan.'),
      LangkahTur(_kunciTab[2], 'Tanya fotografer', 'Obrolan dengan fotografer ada di Chat.'),
    ]);
    if (mounted && !tampil) setState(() => _turTertunda = true);
  }

  @override
  Widget build(BuildContext context) {
    // Kerangka ini tetap terpasang saat tamu berhasil masuk, jadi tur juga dipicu dari perubahan status.
    ref.listen(sesiProvider.select((s) => s.status), (_, baru) {
      if (baru == StatusSesi.masuk) WidgetsBinding.instance.addPostFrameCallback((_) => _turKalauPerlu());
    });
    // ModalRoute.of selalu dibaca supaya kerangka ini dibangun ulang saat halaman di atasnya ditutup.
    final diDepan = ModalRoute.of(context)?.isCurrent ?? true;
    if (_turTertunda && _tab == 0 && diDepan) {
      _turTertunda = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _turKalauPerlu());
    }
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          LayarBeranda(kunciCari: _kunciCari),
          const TabPesananCiis(),
          const _TabSementara(ikon: Ikon.obrolan, judul: 'Belum ada percakapan', isi: 'Tanya fotografer dari halaman profilnya.'),
          const _TabProfil(),
        ],
      ),
      bottomNavigationBar: _MenuBawah(tab: _tab, kunci: _kunciTab, onPilih: (i) => setState(() => _tab = i)),
    );
  }
}

class _MenuBawah extends StatelessWidget {
  const _MenuBawah({required this.tab, required this.onPilih, required this.kunci});
  final int tab;
  final List<GlobalKey> kunci;
  final ValueChanged<int> onPilih;

  @override
  Widget build(BuildContext context) {
    const isi = [
      ('Beranda', Ikon.rumah, Ikon.rumahPenuh),
      ('Pesanan', Ikon.struk, Ikon.strukPenuh),
      ('Chat', Ikon.obrolan, Ikon.obrolanPenuh),
      ('Profil', Ikon.orang, Ikon.orangPenuh),
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CiisWarna.latar,
        border: Border(top: BorderSide(color: CiisWarna.garis)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              for (var i = 0; i < isi.length; i++)
                Expanded(
                  key: kunci[i],
                  child: InkResponse(
                    onTap: () => onPilih(i),
                    child: Semantics(
                      selected: tab == i,
                      label: isi[i].$1,
                      excludeSemantics: true,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(tab == i ? isi[i].$3 : isi[i].$2, size: 24, color: tab == i ? CiisWarna.teksUtama : CiisWarna.teksKedua),
                          const SizedBox(height: 4),
                          Text(
                            isi[i].$1,
                            style: gaya(
                              12,
                              tab == i ? FontWeight.w800 : FontWeight.w600,
                              warna: tab == i ? CiisWarna.teksUtama : CiisWarna.teksKedua,
                            ),
                          ),
                          const SizedBox(height: 4),
                          AnimatedOpacity(
                            opacity: tab == i ? 1 : 0,
                            duration: CiisGerak.pudar,
                            child: Container(
                              width: 4,
                              height: 4,
                              decoration: const BoxDecoration(color: CiisWarna.kuningTua, shape: BoxShape.circle),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Beranda (C021 tanpa akun, C022 dengan akun, C204 memuat).
class LayarBeranda extends ConsumerStatefulWidget {
  const LayarBeranda({super.key, this.kunciCari});

  /// Penanda kolom cari untuk tur singkat.
  final GlobalKey? kunciCari;
  @override
  ConsumerState<LayarBeranda> createState() => _LayarBerandaState();
}

class _LayarBerandaState extends ConsumerState<LayarBeranda> {
  bool _sembunyikanTerakhir = false;

  // Grid Fotografer populer yang terus dimuat saat digulir (halaman 2 dan seterusnya).
  final List<KartuFotografer> _populerLanjut = [];
  int? _halamanBerikutnya;
  bool _memuatPopuler = false;
  Beranda? _dasarPopuler;

  /// Kolom cari dan Filter tetap membuka halaman Cari.
  void _bukaCari() => context.push('/cari');

  /// Satu ketukan langsung ke Hasil: kota dari pencarian terakhir (atau kota bawaan), tanggal fleksibel kalau tidak diisi.
  void _bukaHasil({int? kategori, DateTime? tanggal, ({int id, String nama})? kota}) {
    final f = ref.read(filterCariProvider);
    final terakhir = ref.read(riwayatCariProvider).value?.where((r) => r.kotaId != null).firstOrNull;
    ref.read(filterCariProvider.notifier).ganti(
      FilterCari(
        kotaId: kota?.id ?? terakhir?.kotaId ?? f.kotaId,
        kotaNama: kota?.nama ?? terakhir?.kota ?? f.kotaNama,
        kategoriId: kategori,
        tanggal: tanggal,
      ),
    );
    context.push('/hasil');
  }

  /// Aksi banner dari admin: Hasil, kategori, akhir pekan, atau link luar.
  void _bukaBanner(BannerBeranda b) => switch (b.aksi) {
    'kategori' => _bukaHasil(kategori: int.tryParse(b.nilai ?? '')),
    'akhir_pekan' => _bukaHasil(tanggal: _sabtuBerikutnya()),
    'link' when b.nilai != null => launchUrl(Uri.parse(b.nilai!), mode: LaunchMode.externalApplication),
    _ => _bukaHasil(),
  };

  Future<void> _muatPopulerLagi() async {
    final halaman = _halamanBerikutnya;
    if (_memuatPopuler || halaman == null) return;
    setState(() => _memuatPopuler = true);
    try {
      final r = await ref.read(repoCariProvider).populer(halaman);
      if (!mounted) return;
      setState(() {
        _populerLanjut.addAll(r.kartu);
        _halamanBerikutnya = r.berikutnya;
      });
    } catch (_) {
      // Gagal memuat lanjutan: biarkan, dicoba lagi saat digulir.
    } finally {
      if (mounted) setState(() => _memuatPopuler = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sesi = ref.watch(sesiProvider);
    final beranda = ref.watch(berandaProvider);
    final katalog = ref.watch(katalogProvider).value;
    // Dimuat sejak Beranda tampil supaya kota pencarian terakhir siap dipakai chip dan banner.
    ref.watch(riwayatCariProvider);
    final nama = sesi.pengguna?.nama?.split(' ').first;
    // Beranda dimuat ulang: mulai lagi dari halaman pertama grid populer.
    final b = beranda.value;
    if (b != null && !identical(b, _dasarPopuler)) {
      _dasarPopuler = b;
      _populerLanjut.clear();
      _halamanBerikutnya = b.populerBerikutnya;
    }

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: CiisWarna.tinta,
        onRefresh: () async {
          ref.invalidate(katalogProvider);
          ref.invalidate(berandaProvider);
          await ref.read(berandaProvider.future);
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 600) _muatPopulerLagi();
            return false;
          },
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 0),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: nama == null ? CiisWarna.permukaanRedup : CiisWarna.kuning,
                            child: nama == null
                                ? const Icon(Ikon.orang, color: CiisWarna.teksKedua)
                                : Text(nama.substring(0, 1).toUpperCase(), style: gaya(17, FontWeight.w900)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(nama == null ? 'Halo' : 'Halo, $nama', style: gaya(17, FontWeight.w900))),
                          if (sesi.status != StatusSesi.masuk)
                            FilledButton(
                              onPressed: () => context.push('/masuk'),
                              style: FilledButton.styleFrom(minimumSize: const Size(86, 48), padding: const EdgeInsets.symmetric(horizontal: 16)),
                              child: const Text('Masuk'),
                            )
                          else
                            IconButton.outlined(
                              onPressed: () => tampilPesan(context, 'Belum ada notifikasi.'),
                              icon: const Icon(Ikon.lonceng, size: 20),
                              tooltip: 'Notifikasi',
                              style: IconButton.styleFrom(
                                side: const BorderSide(color: CiisWarna.garis),
                                fixedSize: const Size(46, 46),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 24, CiisJarak.tepiLayar, 8),
                      child: Text('Ada momen spesial?', style: gayaJudul(28), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              // Kolom cari dan Filter menempel di atas saat Beranda digulir (C202).
              SliverPersistentHeader(pinned: true, delegate: _KepalaCari(kunciCari: widget.kunciCari, onCari: _bukaCari)),
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 46,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                        children: [
                          ChipPil(label: 'Semua', terpilih: true, onTap: () => _bukaHasil()),
                          for (final k in katalog?.kategori ?? const <Kategori>[]) ...[
                            const SizedBox(width: 8),
                            ChipPil(
                              label: namaKategoriPendek(k.nama),
                              ikon: Ikon.kategori(k.ikon),
                              onTap: () => _bukaHasil(kategori: k.id),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...beranda.when(
                      loading: () => [const Berdenyut(child: _BerandaMemuat())],
                      error: (e, _) => [SizedBox(height: 340, child: keadaanGagal(e, () => ref.invalidate(berandaProvider)))],
                      data: (b) => [
                        if (b.banner.isNotEmpty) _Banner(b.banner, onTap: _bukaBanner),
                        if (b.pengumuman != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 0),
                            child: KotakPengumuman(judul: b.pengumuman!.judul, isi: b.pengumuman!.isi),
                          ),
                        if (b.terakhirDilihat.isNotEmpty && !_sembunyikanTerakhir) ...[
                          _JudulBagian(
                            'Terakhir dilihat',
                            aksi: 'Hapus',
                            onAksi: () {
                              setState(() => _sembunyikanTerakhir = true);
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: const Text('Terakhir dilihat disembunyikan'),
                                    duration: const Duration(seconds: 4),
                                    action: SnackBarAction(label: 'Urungkan', onPressed: () => setState(() => _sembunyikanTerakhir = false)),
                                  ),
                                );
                            },
                          ),
                          SizedBox(
                            height: 66,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                              itemCount: b.terakhirDilihat.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 8),
                              itemBuilder: (_, i) => KartuTerakhir(b.terakhirDilihat[i]),
                            ),
                          ),
                        ],
                        if (b.untukmu case final u?) ...[
                          _JudulBagian(
                            'Sesuai pencarianmu',
                            sub: u.label,
                            aksi: 'Lihat semua',
                            onAksi: () => _bukaHasil(kategori: u.kategoriId, kota: (id: u.kotaId, nama: u.label.split(' di ').last)),
                          ),
                          SizedBox(
                            height: 220,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                              itemCount: u.kartu.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 10),
                              itemBuilder: (_, i) => SizedBox(width: 172, child: KartuPopuler(u.kartu[i])),
                            ),
                          ),
                        ],
                        if (b.kosongAkhirPekan.isNotEmpty) ...[
                          _JudulBagian('Masih kosong akhir pekan ini', aksi: 'Lihat semua', onAksi: () => _bukaHasil(tanggal: _sabtuBerikutnya())),
                          SizedBox(
                            height: 182,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                              itemCount: b.kosongAkhirPekan.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 10),
                              itemBuilder: (_, i) => KartuKosongAkhirPekan(b.kosongAkhirPekan[i]),
                            ),
                          ),
                        ],
                        _JudulBagian('Fotografer populer', aksi: 'Lihat semua', onAksi: () => _bukaHasil()),
                      ],
                    ),
                  ],
                ),
              ),
              if (b != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.xl),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      mainAxisExtent: 220,
                    ),
                    itemCount: b.populer.length + _populerLanjut.length,
                    itemBuilder: (_, i) => KartuPopuler(i < b.populer.length ? b.populer[i] : _populerLanjut[i - b.populer.length]),
                  ),
                ),
              if (_memuatPopuler)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: CiisJarak.xl),
                    child: Center(child: CircularProgressIndicator(color: CiisWarna.tinta)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  DateTime _sabtuBerikutnya() {
    var t = hariIni().add(const Duration(days: 1));
    while (t.weekday != DateTime.saturday) {
      t = t.add(const Duration(days: 1));
    }
    return t;
  }
}

/// Kolom cari dan tombol Filter yang menempel di atas Beranda.
class _KepalaCari extends SliverPersistentHeaderDelegate {
  _KepalaCari({required this.kunciCari, required this.onCari});
  final GlobalKey? kunciCari;
  final VoidCallback onCari;

  @override
  double get minExtent => 72;
  @override
  double get maxExtent => 72;
  @override
  bool shouldRebuild(_KepalaCari lama) => lama.kunciCari != kunciCari;

  @override
  Widget build(BuildContext context, double geser, bool menempel) => Container(
    color: CiisWarna.latar,
    padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, 8),
    child: Row(
      children: [
        Expanded(
          key: kunciCari,
          child: Material(
            color: CiisWarna.permukaanHalus,
            shape: const StadiumBorder(side: BorderSide(color: CiisWarna.garis)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onCari,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  children: [
                    const Icon(Ikon.cari, size: 20, color: CiisWarna.teksKedua),
                    const SizedBox(width: 8),
                    Text('Cari fotografer atau kota', style: gaya(15, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.outlined(
          onPressed: onCari,
          icon: const Icon(Ikon.filter, size: 20),
          tooltip: 'Filter',
          style: IconButton.styleFrom(side: const BorderSide(color: CiisWarna.garis), fixedSize: const Size(56, 56)),
        ),
      ],
    ),
  );
}

/// Nama kategori pendek untuk chip beranda.
String namaKategoriPendek(String nama) => switch (nama) {
  'Prewedding & Pernikahan' => 'Pernikahan',
  'Keluarga & Potret' => 'Keluarga',
  'Produk & Komersial' => 'Produk',
  _ => nama,
};

class _JudulBagian extends StatelessWidget {
  const _JudulBagian(this.judul, {this.sub, this.aksi, this.onAksi});
  final String judul;
  final String? sub;
  final String? aksi;
  final VoidCallback? onAksi;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 24, 8, 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(judul, style: gayaJudul(19)),
              if (sub != null) Text(sub!, style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
            ],
          ),
        ),
        if (aksi != null)
          TextButton(
            onPressed: onAksi,
            child: Text(aksi!, style: gaya(14, FontWeight.w700, warna: CiisWarna.teksKedua)),
          ),
      ],
    ),
  );
}

/// Banner Beranda dari admin (home_banners), bergeser sendiri setiap 5 detik, dengan titik penanda.
class _Banner extends StatefulWidget {
  const _Banner(this.isi, {required this.onTap});
  final List<BannerBeranda> isi;
  final void Function(BannerBeranda) onTap;

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  final _halaman = PageController();
  int _ke = 0;
  Timer? _waktu;

  @override
  void initState() {
    super.initState();
    _waktu = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_halaman.hasClients && widget.isi.length > 1) {
        _halaman.animateToPage((_ke + 1) % widget.isi.length, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
      }
    });
  }

  @override
  void dispose() {
    _waktu?.cancel();
    _halaman.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isi = widget.isi;
    return Padding(
      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CiisSudut.kartu),
        child: SizedBox(
          height: 160,
          child: Stack(
            children: [
              PageView(
                controller: _halaman,
                onPageChanged: (i) => setState(() => _ke = i),
                children: [
                  for (final b in isi)
                    Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(b.gambar, fit: BoxFit.cover, errorBuilder: (_, _, _) => const ColoredBox(color: CiisWarna.tinta)),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xCC17171C), Color(0x3317171C)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Lebar judul dibatasi supaya patah jadi 2 baris seperti desain.
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 196),
                                child: Text(
                                  b.judul,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: gayaJudul(19).copyWith(color: CiisWarna.diAtasTinta, height: 1.1),
                                ),
                              ),
                              if (b.isi != null) ...[
                                const SizedBox(height: 4),
                                Text(b.isi!, maxLines: 1, overflow: TextOverflow.ellipsis, style: gaya(13, FontWeight.w600, warna: const Color(0xE6FFFFFF))),
                              ],
                              const Spacer(),
                              FilledButton(
                                onPressed: () => widget.onTap(b),
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 20)),
                                child: Text(b.tombol, style: gaya(14, FontWeight.w800)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              Positioned(
                right: 16,
                bottom: 12,
                child: Semantics(
                  label: 'Banner ${_ke + 1} dari ${isi.length}',
                  child: Row(
                    children: [
                      for (var i = 0; i < isi.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(left: 6),
                          width: i == _ke ? 16 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: i == _ke ? 1 : 0.5),
                            borderRadius: BorderRadius.circular(CiisSudut.penuh),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Banner pengumuman dari admin (C175).
class KotakPengumuman extends StatelessWidget {
  const KotakPengumuman({super.key, required this.judul, required this.isi});
  final String judul;
  final String isi;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: CiisWarna.kuningMuda, borderRadius: BorderRadius.circular(CiisSudut.kartuKecil)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Ikon.info, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(judul, style: gaya(14, FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                isi,
                style: gaya(13, FontWeight.w500, warna: CiisWarna.teksKedua),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Kerangka saat beranda dimuat (C204).
class _BerandaMemuat extends StatelessWidget {
  const _BerandaMemuat();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 24, 0, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kerangka(lebar: 170, tinggi: 20),
        const SizedBox(height: 16),
        SizedBox(
          height: 240,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            children: const [
              Kerangka(lebar: 236, tinggi: 240, radius: CiisSudut.kartu),
              SizedBox(width: 8),
              Kerangka(lebar: 236, tinggi: 240, radius: CiisSudut.kartu),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TabSementara extends StatelessWidget {
  const _TabSementara({required this.ikon, required this.judul, required this.isi});
  final IconData ikon;
  final String judul;
  final String isi;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: KeadaanLayar(ikon: ikon, judul: judul, isi: isi),
  );
}

/// Tab Profil sementara: identitas, Fotografer favorit, dan Keluar. Halaman lengkap (C094) menyusul.
class _TabProfil extends ConsumerWidget {
  const _TabProfil();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesi = ref.watch(sesiProvider);
    final p = sesi.pengguna;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(CiisJarak.tepiLayar),
        children: [
          Text('Profil', style: gayaJudul(28)),
          const SizedBox(height: CiisJarak.lg),
          if (p == null) ...[
            Text(
              'Masuk untuk menyimpan fotografer favorit dan melihat pesananmu.',
              style: gaya(15, FontWeight.w500, warna: CiisWarna.teksKedua),
            ),
            const SizedBox(height: CiisJarak.lg),
            FilledButton(onPressed: () => context.push('/masuk'), child: const Text('Masuk atau daftar')),
          ] else ...[
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: CiisWarna.kuning,
                  child: Text((p.nama ?? '?').substring(0, 1).toUpperCase(), style: gaya(20, FontWeight.w900)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.nama ?? '', style: gaya(17, FontWeight.w900)),
                      Text(p.nomorTampil, style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: CiisJarak.lg),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Ikon.hati),
              title: Text('Fotografer favorit', style: gaya(15, FontWeight.w700)),
              trailing: const Icon(Ikon.caretKanan, size: 16),
              onTap: () => context.push('/favorit'),
            ),
            const Divider(),
            const SizedBox(height: CiisJarak.lg),
            OutlinedButton(onPressed: () => ref.read(sesiProvider.notifier).keluar(), child: const Text('Keluar')),
          ],
        ],
      ),
    );
  }
}

/// Fotografer favorit (C123).
class LayarFavorit extends ConsumerWidget {
  const LayarFavorit({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_favoritProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Fotografer favorit')),
      body: data.when(
        loading: () => const KerangkaDaftar(),
        error: (e, _) => keadaanGagal(e, () => ref.invalidate(_favoritProvider)),
        data: (daftar) => daftar.isEmpty
            ? KeadaanLayar(
                ikon: Ikon.hati,
                judul: 'Belum ada favorit',
                isi: 'Ketuk ikon hati di kartu fotografer untuk menyimpannya di sini.',
                tombol: 'Cari fotografer',
                onTombol: () => context.push('/cari'),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(CiisJarak.tepiLayar),
                itemCount: daftar.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (_, i) => KartuHasil(daftar[i]),
              ),
      ),
    );
  }
}

final _favoritProvider = FutureProvider.autoDispose<List<KartuFotografer>>((ref) async {
  final d = await ref.read(repoCariProvider).daftarFavorit();
  return d;
});
