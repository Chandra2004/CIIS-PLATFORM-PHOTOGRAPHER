import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/format.dart';
import '../../core/galat.dart';
import '../../ui/ikon.dart';
import '../pengajuan/katalog.dart';
import 'kalender.dart';
import 'model_cari.dart';
import 'repo_cari.dart';
import 'widget_cari.dart';

/// Halaman Cari fotografer (C023): satu-satunya halaman cari, saran muncul langsung di bawah kolom (ALUR 3.2).
class LayarCari extends ConsumerStatefulWidget {
  const LayarCari({super.key});
  @override
  ConsumerState<LayarCari> createState() => _LayarCariState();
}

class _LayarCariState extends ConsumerState<LayarCari> {
  late final _kolom = TextEditingController(text: ref.read(filterCariProvider).kata ?? '');
  final _fokus = FocusNode();
  Timer? _tunda;
  ({List<Saran> saran, String? mungkin})? _saran;

  @override
  void dispose() {
    _tunda?.cancel();
    _kolom.dispose();
    _fokus.dispose();
    super.dispose();
  }

  FilterCari get _f => ref.read(filterCariProvider);
  void _ganti(FilterCari f) => ref.read(filterCariProvider.notifier).ganti(f);

  void _ketik(String kata) {
    _tunda?.cancel();
    setState(() {});
    if (kata.trim().length < 2) {
      setState(() => _saran = null);
      return;
    }
    _tunda = Timer(const Duration(milliseconds: 250), () async {
      try {
        final s = await ref.read(repoCariProvider).saran(kata.trim());
        if (mounted && _kolom.text == kata) setState(() => _saran = s);
      } on GalatApi {
        // Saran hanya bantuan; kalau gagal, pengguna tetap bisa menekan Cari.
      }
    });
  }

  Future<void> _cari() async {
    var f = _f.salin(kata: () => _kolom.text.trim().isEmpty ? null : _kolom.text.trim(), persis: false);
    if (f.kotaId == null) {
      if (await _pilihKota() == null) return;
      f = _f.salin(kata: () => f.kata, persis: false);
    }
    // Tanpa tanggal tetap bisa mencari: hasilnya tanggal fleksibel (Kapan saja).
    _ganti(f);
    if (mounted) context.push('/hasil');
  }

  Future<int?> _pilihKota() async {
    final kota = await pilihKota(context);
    if (kota != null) _ganti(_f.salin(kotaId: kota.id, kotaNama: kota.nama));
    return kota?.id;
  }

  void _pilihSaran(Saran s) {
    switch (s.jenis) {
      case 'fotografer':
        context.push('/fotografer/${s.slug}');
      case 'kota':
        final kota = ref.read(katalogProvider).value?.kota.where((k) => k.id == s.id).firstOrNull;
        if (kota != null && !kota.aktif) {
          tampilPesan(context, 'Ciis belum tersedia di ${kota.nama}. Segera hadir.');
          return;
        }
        _kolom.clear();
        _ganti(_f.salin(kotaId: s.id, kotaNama: s.label, kata: () => null));
        setState(() => _saran = null);
      case 'kategori':
        _kolom.clear();
        _ganti(_f.salin(kategoriId: () => s.id, jenisFotoId: () => null, kata: () => null));
        setState(() => _saran = null);
        _cari();
      default: // jenis_foto
        final jenis = ref.read(katalogProvider).value?.jenis(s.id);
        _ganti(_f.salin(jenisFotoId: () => s.id, kategoriId: () => jenis?.kategoriId, kata: () => null));
        setState(() => _saran = null);
        _kolom.clear();
        _cari();
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(filterCariProvider);
    final katalog = ref.watch(katalogProvider).value;
    final mengetik = _kolom.text.trim().length >= 2;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, CiisJarak.tepiLayar, 0),
              child: Row(
                children: [
                  IconButton(onPressed: () => context.pop(), icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali'),
                  Expanded(
                    child: TextField(
                      controller: _kolom,
                      focusNode: _fokus,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: _ketik,
                      onSubmitted: (_) => _cari(),
                      style: gaya(15.5, FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'Cari fotografer atau kota',
                        prefixIcon: const Icon(Ikon.cari, size: 20),
                        suffixIcon: _kolom.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _kolom.clear();
                                  _ketik('');
                                },
                                icon: const Icon(Ikon.silangTipis, size: 18),
                                tooltip: 'Hapus',
                              ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 16),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(CiisSudut.penuh)),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(CiisSudut.penuh),
                          borderSide: const BorderSide(color: CiisWarna.tinta, width: 2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(CiisSudut.penuh),
                          borderSide: const BorderSide(color: CiisWarna.tinta, width: 2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: mengetik
                  ? _DaftarSaran(
                      saran: _saran,
                      kata: _kolom.text.trim(),
                      onPilih: _pilihSaran,
                      onMungkin: (m) {
                        _kolom.text = m;
                        _ketik(m);
                      },
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, CiisJarak.xl),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: _KotakPilihan(label: 'Kota', nilai: f.kotaNama, ikon: Ikon.pin, onTap: _pilihKota),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 7,
                              child: _KotakPilihan(
                                label: 'Tanggal acara',
                                nilai: f.tanggal == null ? 'Kapan saja' : tanggalTanpaTahun(f.tanggal!),
                                ikon: Ikon.kalender,
                                onTap: () async {
                                  final t = await pilihTanggal(context, awal: f.tanggal, bolehFleksibel: true);
                                  if (t == tanggalFleksibel) {
                                    _ganti(_f.salin(fleksibel: true));
                                  } else if (t != null) {
                                    _ganti(_f.salin(tanggal: t));
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 44,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              ChipPil(
                                label: 'Semua',
                                kecil: true,
                                terpilih: f.kategoriId == null,
                                onTap: () => _ganti(_f.salin(kategoriId: () => null, jenisFotoId: () => null)),
                              ),
                              for (final k in katalog?.kategori ?? const <Kategori>[]) ...[
                                const SizedBox(width: 8),
                                ChipPil(
                                  label: k.nama,
                                  kecil: true,
                                  terpilih: f.kategoriId == k.id,
                                  onTap: () => _ganti(_f.salin(kategoriId: () => k.id, jenisFotoId: () => null)),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        TombolUtamaCari(onPressed: _cari),
                        const _RiwayatCari(),
                        const SizedBox(height: 24),
                        Text('Populer minggu ini', style: gaya(15, FontWeight.w800)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final p
                                in ref.watch(berandaProvider).value?.pencarianPopuler ?? const ['Wisuda', 'Prewedding', 'Keluarga'])
                              ChipPil(
                                label: p,
                                kecil: true,
                                onTap: () {
                                  _kolom.text = p;
                                  _cari();
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class TombolUtamaCari extends StatelessWidget {
  const TombolUtamaCari({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Ikon.cariTebal, size: 20), SizedBox(width: 8), Text('Cari')]),
  );
}

/// Kotak Kota/Tanggal: sebelum dipilih tertulis labelnya, sesudah dipilih label hilang dan diganti nilainya.
class _KotakPilihan extends StatelessWidget {
  const _KotakPilihan({required this.label, required this.nilai, required this.ikon, required this.onTap});
  final String label;
  final String? nilai;
  final IconData ikon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: nilai == null ? 'Pilih $label' : '$label: $nilai',
    excludeSemantics: true,
    child: Material(
      color: CiisWarna.latar,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
        side: const BorderSide(color: CiisWarna.garis),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
            child: Row(
              children: [
                Icon(ikon, size: 20, color: CiisWarna.teksKedua),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nilai ?? label,
                    style: nilai == null ? gaya(14.5, FontWeight.w600, warna: CiisWarna.teksKedua) : gaya(14.5, FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Pencarian terakhir dengan X per baris dan Hapus semua.
/// Hapus langsung disembunyikan dengan snackbar "Urungkan" 4 detik; server baru dihubungi kalau tidak diurungkan.
class _RiwayatCari extends ConsumerStatefulWidget {
  const _RiwayatCari();
  @override
  ConsumerState<_RiwayatCari> createState() => _RiwayatCariState();
}

class _RiwayatCariState extends ConsumerState<_RiwayatCari> {
  final _disembunyikan = <int>{};
  var _semuaDisembunyikan = false;

  void hapus([int? id]) {
    setState(() => id == null ? _semuaDisembunyikan = true : _disembunyikan.add(id));
    final repo = ref.read(repoCariProvider);
    final pesan = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    pesan
        .showSnackBar(
          SnackBar(
            content: Text(id == null ? 'Riwayat pencarian dihapus' : 'Pencarian dihapus'),
            duration: const Duration(seconds: 4),
            action: SnackBarAction(label: 'Urungkan', onPressed: () {}),
          ),
        )
        .closed
        .then((alasan) async {
          if (alasan == SnackBarClosedReason.action) {
            if (mounted) setState(() => id == null ? _semuaDisembunyikan = false : _disembunyikan.remove(id));
            return;
          }
          try {
            await repo.hapusRiwayat(id);
          } on GalatApi catch (g) {
            if (mounted) {
              setState(() => id == null ? _semuaDisembunyikan = false : _disembunyikan.remove(id));
              tampilPesan(context, g.pesan);
            }
            return;
          }
          if (mounted) ref.invalidate(riwayatCariProvider);
        });
  }

  @override
  Widget build(BuildContext context) {
    final daftar = _semuaDisembunyikan
        ? const <RiwayatCari>[]
        : (ref.watch(riwayatCariProvider).value ?? const <RiwayatCari>[]).where((r) => !_disembunyikan.contains(r.id)).toList();
    return AnimatedSize(
      duration: CiisGerak.pudar,
      curve: CiisGerak.kurva,
      alignment: Alignment.topCenter,
      child: daftar.isEmpty ? const SizedBox(width: double.infinity) : _isi(daftar),
    );
  }

  Widget _isi(List<RiwayatCari> daftar) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: Text('Pencarian terakhir', style: gaya(15, FontWeight.w800))),
            TautanTeksKecil('Hapus semua', onTap: () => hapus()),
          ],
        ),
        for (final r in daftar.take(3)) ...[
          InkWell(
            onTap: () {
              final f = ref.read(filterCariProvider);
              ref
                  .read(filterCariProvider.notifier)
                  .ganti(
                    f.salin(
                      kotaId: r.kotaId,
                      kotaNama: r.kota,
                      tanggal: r.tanggal != null && !r.tanggal!.isBefore(tanggalPalingCepat) ? r.tanggal : null,
                      kata: () => r.kata,
                      kategoriId: () => r.kategoriId,
                      jenisFotoId: () => null,
                    ),
                  );
              if (ref.read(filterCariProvider).lengkap) {
                context.push('/hasil');
              } else {
                tampilPesan(context, 'Tanggal itu sudah lewat. Pilih tanggal baru.');
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  const Icon(Ikon.riwayat, size: 20, color: CiisWarna.teksKedua),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text([?r.kata, ?r.kota].join(', '), style: gaya(15, FontWeight.w800)),
                        if (r.tanggal != null)
                          Text(tanggalSedang(r.tanggal!), style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => hapus(r.id),
                    icon: const Icon(Ikon.silangTipis, size: 18, color: CiisWarna.teksKedua),
                    tooltip: 'Hapus pencarian ini',
                  ),
                ],
              ),
            ),
          ),
          const Divider(),
        ],
      ],
    );
  }
}

class TautanTeksKecil extends StatelessWidget {
  const TautanTeksKecil(this.label, {super.key, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(label, style: gaya(13.5, FontWeight.w800).copyWith(decoration: TextDecoration.underline)),
    ),
  );
}

/// Saran saat mengetik, termasuk "Mungkin maksudmu" untuk salah ketik.
class _DaftarSaran extends StatelessWidget {
  const _DaftarSaran({required this.saran, required this.kata, required this.onPilih, required this.onMungkin});
  final ({List<Saran> saran, String? mungkin})? saran;
  final String kata;
  final ValueChanged<Saran> onPilih;
  final ValueChanged<String> onMungkin;

  IconData _ikon(String jenis) => switch (jenis) {
    'kota' => Ikon.pin,
    'fotografer' => Ikon.orang,
    'kategori' => Ikon.semua,
    _ => Ikon.kamera,
  };

  @override
  Widget build(BuildContext context) {
    final s = saran;
    if (s == null) return const Center(child: CircularProgressIndicator());
    if (s.saran.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(CiisJarak.tepiLayar),
        children: [
          Text('Tidak ada yang cocok dengan "$kata".', style: gaya(15, FontWeight.w600, warna: CiisWarna.teksKedua)),
          if (s.mungkin != null) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: () => onMungkin(s.mungkin!),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Mungkin maksudmu ', style: gaya(15, FontWeight.w600)),
                    TextSpan(
                      text: s.mungkin,
                      style: gaya(15, FontWeight.w900).copyWith(decoration: TextDecoration.underline),
                    ),
                    TextSpan(text: '?', style: gaya(15, FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: s.saran.length,
      itemBuilder: (_, i) {
        final x = s.saran[i];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
          leading: CircleAvatar(
            backgroundColor: CiisWarna.permukaanRedup,
            child: Icon(_ikon(x.jenis), size: 18, color: CiisWarna.teksUtama),
          ),
          title: Text(x.label, style: gaya(15, FontWeight.w800)),
          subtitle: x.keterangan == null ? null : Text(x.keterangan!, style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
          onTap: () => onPilih(x),
        );
      },
    );
  }
}

/// Lembar Kota (C025): kota terbuka bisa dipilih, kota lain berlabel Segera hadir.
/// Lembar pilih kota, dipakai di Cari dan chip Kota di Hasil.
Future<Kota?> pilihKota(BuildContext context) =>
    showModalBottomSheet<Kota>(context: context, isScrollControlled: true, builder: (_) => const _LembarKota());

class _LembarKota extends ConsumerStatefulWidget {
  const _LembarKota();
  @override
  ConsumerState<_LembarKota> createState() => _LembarKotaState();
}

class _LembarKotaState extends ConsumerState<_LembarKota> {
  String _kata = '';

  @override
  Widget build(BuildContext context) {
    final katalog = ref.watch(katalogProvider);
    final terpilih = ref.watch(filterCariProvider).kotaId;
    final daftar = (katalog.value?.kota ?? const <Kota>[]).where((k) => k.nama.toLowerCase().contains(_kata.toLowerCase())).toList()
      ..sort((a, b) => a.aktif == b.aktif ? a.nama.compareTo(b.nama) : (a.aktif ? -1 : 1));
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const KepalaLembar('Kota'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
              child: TextField(
                onChanged: (v) => setState(() => _kata = v),
                decoration: InputDecoration(
                  hintText: 'Cari kota',
                  prefixIcon: const Icon(Ikon.cari, size: 18),
                  fillColor: CiisWarna.permukaanHalus,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CiisSudut.penuh), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(CiisSudut.penuh),
                    borderSide: const BorderSide(color: CiisWarna.tinta, width: 2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                itemCount: daftar.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, i) {
                  final k = daftar[i];
                  return InkWell(
                    onTap: k.aktif
                        ? () => Navigator.pop(context, k)
                        : () => tampilPesan(context, 'Ciis belum tersedia di ${k.nama}. Segera hadir.'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(k.nama, style: gaya(15.5, FontWeight.w800)),
                                Text(
                                  k.aktif ? 'Kota layanan Ciis' : 'Segera hadir',
                                  style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                                ),
                              ],
                            ),
                          ),
                          if (k.aktif && k.id == terpilih) const Icon(Ikon.centangLingkaran, size: 24),
                          if (!k.aktif)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: CiisWarna.permukaanRedup,
                                borderRadius: BorderRadius.circular(CiisSudut.penuh),
                              ),
                              child: Text('Segera hadir', style: gaya(12, FontWeight.w800)),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const Padding(padding: EdgeInsets.all(CiisJarak.tepiLayar), child: _InfoKotaLain()),
          ],
        ),
      ),
    );
  }
}

class _InfoKotaLain extends StatelessWidget {
  const _InfoKotaLain();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.isian)),
    child: Row(
      children: [
        const Icon(Ikon.lonceng, size: 16),
        const SizedBox(width: 8),
        Text('Kota lain segera hadir.', style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
      ],
    ),
  );
}
