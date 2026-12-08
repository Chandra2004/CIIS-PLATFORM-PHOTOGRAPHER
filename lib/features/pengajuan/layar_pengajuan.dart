import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/api.dart';
import '../../core/galat.dart';
import '../../ui/ikon.dart';
import '../../ui/komponen.dart';
import '../auth/sesi.dart';
import 'katalog.dart';
import 'layar_kamera.dart';
import 'repo_pengajuan.dart';

const _judulBagian = ['Data diri dan layanan', 'Foto KTP dan cek wajah', 'Portofolio'];
const _kunciBagian = ['basics', 'identity', 'portfolio'];

/// Pengajuan jadi fotografer, 3 langkah tersimpan otomatis sebagai draf (ALUR 4.1). Paket, rekening,
/// dan data lain diisi setelah disetujui di kartu Siap terima pesanan (ALUR 4.1a).
class LayarPengajuan extends ConsumerStatefulWidget {
  const LayarPengajuan({super.key, this.mulai = 0, this.perbaiki = false});
  final int mulai;

  /// Dibuka dari Perbaiki pengajuan: hanya satu bagian, lalu kembali ke daftar.
  final bool perbaiki;

  @override
  ConsumerState<LayarPengajuan> createState() => _LayarPengajuanState();
}

class _LayarPengajuanState extends ConsumerState<LayarPengajuan> {
  late int _langkah = widget.mulai;
  bool _memproses = false;
  final _kunciLangkah = List.generate(3, (_) => GlobalKey<_LangkahState>());

  Future<void> _lanjut() async {
    final langkah = _kunciLangkah[_langkah].currentState;
    if (langkah == null) return;
    setState(() => _memproses = true);
    try {
      final baru = await langkah.simpan();
      if (baru != null) ref.read(drafProvider.notifier).ganti(baru);
      if (!mounted) return;
      if (widget.perbaiki) {
        context.pop();
      } else if (_langkah < 2) {
        setState(() => _langkah++);
      } else {
        await _konfirmasiKirim();
      }
    } on GalatApi catch (g) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(g.pesan)));
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  /// Dialog M022, lalu kirim. Setelah terkirim, sesi dimuat ulang dan router membuka layar status.
  Future<void> _konfirmasiKirim() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const CircleAvatar(
          radius: 28,
          backgroundColor: CiisWarna.permukaanRedup,
          child: Icon(Icons.send_outlined, color: CiisWarna.tinta),
        ),
        title: const Text('Kirim pengajuan?', textAlign: TextAlign.center),
        content: const Text('Diperiksa maksimal 2x24 jam.', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kirim pengajuan')),
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cek lagi')),
            ],
          ),
        ],
      ),
    );
    if (ya != true) return;
    setState(() => _memproses = true);
    try {
      ref.read(drafProvider.notifier).ganti(await ref.read(repoPengajuanProvider).kirim());
      await ref.read(sesiProvider.notifier).muat();
    } on GalatApi catch (g) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(g.pesan)));
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draf = ref.watch(drafProvider);
    final katalog = ref.watch(katalogProvider);
    final teks = Theme.of(context).textTheme;
    return PopScope(
      canPop: _langkah == 0,
      onPopInvokedWithResult: (sudah, _) {
        if (!sudah && _langkah > 0) setState(() => _langkah--);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _langkah == 0
              ? null
              : IconButton(icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali', onPressed: () => setState(() => _langkah--)),
          automaticallyImplyLeading: false,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pengajuan fotografer'),
              Text('Langkah ${_langkah + 1} dari 3, sekitar 3 menit', style: teks.bodySmall),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, 4),
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: Container(
                        height: 4,
                        margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
                        decoration: BoxDecoration(
                          color: i <= _langkah ? CiisWarna.tinta : CiisWarna.garis,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        body: switch ((draf, katalog)) {
          // Hanya langkah yang sedang dibuka yang dibangun, supaya isiannya selalu dari draf terbaru.
          (AsyncData(value: final d), AsyncData(value: final k)) => switch (_langkah) {
            0 => _DataDiri(key: _kunciLangkah[0], draf: d, katalog: k),
            1 => _Identitas(key: _kunciLangkah[1], draf: d, katalog: k),
            _ => _Portofolio(key: _kunciLangkah[2], draf: d, katalog: k),
          },
          (AsyncError(error: final e), _) || (_, AsyncError(error: final e)) => _Gagal(
            pesan: e is GalatApi ? e.pesan : 'Ada gangguan.',
            ulangi: () {
              ref.invalidate(katalogProvider);
              ref.read(drafProvider.notifier).muatUlang();
            },
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
        bottomNavigationBar: BilahBawah(
          child: TombolUtama(
            label: widget.perbaiki ? 'Simpan' : (_langkah == 2 ? 'Kirim pengajuan' : 'Lanjut'),
            memproses: _memproses,
            onPressed: draf.hasValue ? _lanjut : null,
          ),
        ),
      ),
    );
  }
}

class _Gagal extends StatelessWidget {
  const _Gagal({required this.pesan, required this.ulangi});
  final String pesan;
  final VoidCallback ulangi;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(pesan, textAlign: TextAlign.center),
        const SizedBox(height: CiisJarak.md),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(160, 48)),
          onPressed: ulangi,
          child: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}

/// Kerangka satu langkah: judul, keterangan, kekurangan dari server, alasan penolakan admin, dan isian.
abstract class _Langkah extends ConsumerStatefulWidget {
  const _Langkah({super.key, required this.draf, required this.katalog});
  final Draf draf;
  final Katalog katalog;
}

abstract class _LangkahState<T extends _Langkah> extends ConsumerState<T> {
  int get indeks;
  String? get keterangan => null;

  /// Simpan isian ke server. Kembalikan draf baru, atau lempar GalatApi.
  Future<Draf?> simpan();

  List<Widget> isian(BuildContext context);

  RepoPengajuan get repo => ref.read(repoPengajuanProvider);

  @override
  Widget build(BuildContext context) {
    final teks = Theme.of(context).textTheme;
    final bagian = (widget.draf['sections'] as Map)[_kunciBagian[indeks]] as Map;
    final catatan = (widget.draf['review_notes'] as Map?)?[_kunciBagian[indeks]] as String?;
    return ListView(
      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, CiisJarak.md, CiisJarak.tepiLayar, CiisJarak.xl),
      children: [
        Text(_judulBagian[indeks], style: teks.titleLarge),
        if (keterangan != null) ...[
          const SizedBox(height: CiisJarak.xs),
          Text(keterangan!, style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua)),
        ],
        if (catatan != null) ...[const SizedBox(height: CiisJarak.md), _Pesan(catatan, merah: true)],
        ...isian(context),
        if (bagian['lengkap'] != true && (bagian['kurang'] as List).isNotEmpty) ...[
          const SizedBox(height: CiisJarak.md),
          for (final k in bagian['kurang'] as List) Padding(padding: const EdgeInsets.only(top: 4), child: _Pesan(k as String)),
        ],
      ],
    );
  }
}

class _Pesan extends StatelessWidget {
  const _Pesan(this.teks, {this.merah = false});
  final String teks;
  final bool merah;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    decoration: BoxDecoration(color: merah ? CiisWarna.merahMuda : CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(12)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(merah ? Ikon.peringatan : Ikon.info, size: 16, color: merah ? CiisWarna.merah : CiisWarna.teksKedua),
        const SizedBox(width: 8),
        Expanded(
          child: Text(teks, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: merah ? CiisWarna.merah : CiisWarna.teksKedua)),
        ),
      ],
    ),
  );
}

Widget _label(BuildContext c, String t) => Padding(
  padding: const EdgeInsets.only(top: CiisJarak.md, bottom: CiisJarak.sm),
  child: Text(t, style: Theme.of(c).textTheme.labelLarge),
);

Widget _pilihan<T>({required T? nilai, required List<(T, String)> isi, required ValueChanged<T?> ubah, String? petunjuk}) =>
    DropdownButtonFormField<T>(
      initialValue: nilai,
      isExpanded: true,
      hint: petunjuk == null ? null : Text(petunjuk),
      items: [for (final (v, t) in isi) DropdownMenuItem(value: v, child: Text(t))],
      onChanged: ubah,
    );

Widget _chip(String label, bool pilih, VoidCallback tekan) => FilterChip(
  label: Text(label),
  selected: pilih,
  showCheckmark: false,
  onSelected: (_) => tekan(),
  selectedColor: CiisWarna.tinta,
  labelStyle: TextStyle(color: pilih ? CiisWarna.diAtasTinta : CiisWarna.teksUtama, fontWeight: FontWeight.w700),
  shape: StadiumBorder(side: BorderSide(color: pilih ? CiisWarna.tinta : CiisWarna.garis)),
  backgroundColor: CiisWarna.latar,
);

/// Kotak pilih file (foto KTP, cek wajah, foto alat).
class _KotakFile extends StatelessWidget {
  const _KotakFile({required this.label, required this.ikon, required this.ada, required this.tekan, this.labelAda = 'Terupload'});
  final String label;
  final IconData ikon;
  final bool ada;
  final String labelAda;
  final VoidCallback tekan;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: tekan,
    borderRadius: BorderRadius.circular(CiisSudut.isian),
    child: Container(
      height: 96,
      decoration: BoxDecoration(
        color: ada ? CiisWarna.permukaanHalus : CiisWarna.latar,
        borderRadius: BorderRadius.circular(CiisSudut.isian),
        border: Border.all(color: ada ? CiisWarna.permukaanHalus : CiisWarna.garis, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(ada ? Icons.check_circle : ikon, color: ada ? CiisWarna.hijau : CiisWarna.teksUtama, size: 24),
          const SizedBox(height: 4),
          Text(ada ? labelAda : label, style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------- 1. Data diri dan layanan

class _DataDiri extends _Langkah {
  const _DataDiri({super.key, required super.draf, required super.katalog});
  @override
  ConsumerState<_DataDiri> createState() => _DataDiriState();
}

class _DataDiriState extends _LangkahState<_DataDiri> {
  late final Map d = widget.draf['basics'] as Map;
  late final _nama = TextEditingController(text: (d['ktp_name'] as String?) ?? ref.read(sesiProvider).pengguna?.nama);
  late final _ig = TextEditingController(text: d['instagram'] as String?);
  late int? _kota = d['home_city_id'] as int?;
  late int? _kecamatan = d['district_id'] as int?;
  late final Set<int> _kategori = {...(d['category_ids'] as List? ?? const []).cast<int>()};

  @override
  int get indeks => 0;

  @override
  Future<Draf?> simpan() {
    if (_nama.text.trim().length < 3) throw const GalatApi('isian', 'Isi nama sesuai KTP.');
    if (_kota == null) throw const GalatApi('isian', 'Pilih kota domisili.');
    if (_kecamatan == null) throw const GalatApi('isian', 'Pilih kecamatan area dasar.');
    if (_kategori.isEmpty) throw const GalatApi('isian', 'Pilih minimal 1 kategori.');
    return repo.dataDiri(
      namaKtp: _nama.text.trim(),
      kotaId: _kota!,
      kecamatanId: _kecamatan!,
      kategori: _kategori.toList(),
      instagram: _ig.text.trim(),
    );
  }

  @override
  List<Widget> isian(BuildContext context) {
    final kecamatan = widget.katalog.kota.where((k) => k.id == _kota).expand((k) => k.kecamatan).toList();
    return [
      _label(context, 'Nama sesuai KTP'),
      TextField(controller: _nama, textCapitalization: TextCapitalization.words),
      _label(context, 'Kota domisili'),
      _pilihan<int>(
        nilai: _kota,
        petunjuk: 'Pilih kota',
        isi: [for (final k in widget.katalog.kota) (k.id, k.aktif ? k.nama : '${k.nama} (segera hadir)')],
        ubah: (v) => setState(() {
          _kota = v;
          _kecamatan = null;
        }),
      ),
      _label(context, 'Kecamatan area dasar'),
      // Kunci per kota supaya pilihan kecamatan lama hilang saat kota diganti.
      KeyedSubtree(
        key: ValueKey(_kota),
        child: _pilihan<int>(
          nilai: kecamatan.any((k) => k.id == _kecamatan) ? _kecamatan : null,
          petunjuk: kecamatan.isEmpty ? 'Pilih kota dulu' : 'Pilih kecamatan',
          isi: [for (final k in kecamatan) (k.id, k.nama)],
          ubah: (v) => setState(() => _kecamatan = v),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text('Untuk menghitung jarak. Tidak ditampilkan ke pelanggan.', style: Theme.of(context).textTheme.bodySmall),
      ),
      _label(context, 'Kategori yang kamu layani'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final k in widget.katalog.kategori)
            _chip(k.nama, _kategori.contains(k.id), () => setState(() => _kategori.contains(k.id) ? _kategori.remove(k.id) : _kategori.add(k.id))),
        ],
      ),
      _label(context, 'Instagram (opsional)'),
      TextField(
        controller: _ig,
        decoration: const InputDecoration(hintText: '@namakamu'),
      ),
    ];
  }
}

// ---------------------------------------------------------------- 2. Foto KTP dan cek wajah

class _Identitas extends _Langkah {
  const _Identitas({super.key, required super.draf, required super.katalog});
  @override
  ConsumerState<_Identitas> createState() => _IdentitasState();
}

class _IdentitasState extends _LangkahState<_Identitas> {
  late final Map d = widget.draf['identity'] as Map;
  final _nik = TextEditingController();
  String? _fotoKtp;
  String? _selfie;

  @override
  int get indeks => 1;
  @override
  String? get keterangan => 'Foto KTP dan wajah hanya dilihat admin Ciis untuk verifikasi.';

  @override
  Future<Draf?> simpan() {
    if (_nik.text.isEmpty && d['nik_masked'] == null) throw const GalatApi('isian', 'Isi NIK, 16 angka.');
    if (_nik.text.isNotEmpty && _nik.text.length != 16) throw const GalatApi('isian', 'NIK terdiri dari 16 angka.');
    if (_fotoKtp == null && d['ktp_photo'] != true) throw const GalatApi('isian', 'Foto KTP dulu.');
    if (_selfie == null && d['selfie'] != true) throw const GalatApi('isian', 'Selesaikan cek wajah dulu.');
    return repo.identitas(nik: _nik.text, fotoKtp: _fotoKtp, selfie: _selfie, lolosCekWajah: _selfie != null);
  }

  @override
  List<Widget> isian(BuildContext context) => [
    const SizedBox(height: CiisJarak.md),
    Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Foto KTP', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: CiisJarak.sm),
              _KotakFile(
                label: 'Foto KTP',
                ikon: Icons.badge_outlined,
                ada: _fotoKtp != null || d['ktp_photo'] == true,
                tekan: () async {
                  final f = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const LayarFotoKtp()));
                  if (f != null) setState(() => _fotoKtp = f);
                },
              ),
            ],
          ),
        ),
        const SizedBox(width: CiisJarak.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Cek wajah', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: CiisJarak.sm),
              _KotakFile(
                label: 'Mulai cek wajah',
                labelAda: 'Wajah terdeteksi',
                ikon: Icons.face_retouching_natural,
                ada: _selfie != null || d['selfie'] == true,
                tekan: () async {
                  final f = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const LayarCekWajah()));
                  if (f != null) setState(() => _selfie = f);
                },
              ),
            ],
          ),
        ),
      ],
    ),
    _label(context, 'NIK'),
    TextField(
      controller: _nik,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(16)],
      decoration: InputDecoration(
        hintText: (d['nik_masked'] as String?) ?? '16 angka',
        helperText: 'Samakan dengan angka di foto KTP-mu.',
      ),
    ),
  ];
}

// ---------------------------------------------------------------- 3. Portofolio

class _Portofolio extends _Langkah {
  const _Portofolio({super.key, required super.draf, required super.katalog});
  @override
  ConsumerState<_Portofolio> createState() => _PortofolioState();
}

class _PortofolioState extends _LangkahState<_Portofolio> {
  late final List<String> _tersimpan = [
    for (final f in ((widget.draf['portfolio'] as Map)['photos'] as List? ?? const [])) urlGambar(f['url'] as String),
  ];
  List<String> _baru = [];
  bool _kamera = false;
  bool _setuju = false;

  @override
  int get indeks => 2;
  @override
  String? get keterangan => 'Pilih 6 foto terbaik dari galeri HP. Album lain bisa ditambah setelah disetujui.';

  @override
  Future<Draf?> simpan() async {
    if (_baru.isEmpty && _tersimpan.length != 6) throw const GalatApi('isian', 'Pilih 6 foto terbaik.');
    if (!_kamera) throw const GalatApi('isian', 'Centang pernyataan kamera DSLR atau mirrorless milik sendiri.');
    if (!_setuju) throw const GalatApi('isian', 'Centang Syarat Mitra Fotografer dulu.');
    return _baru.isEmpty ? null : repo.portofolio(_baru);
  }

  Future<void> _pilihFoto() async {
    // imageQuality membuat image_picker menyimpan ulang sebagai JPG, termasuk foto HEIC.
    final foto = await ImagePicker().pickMultiImage(imageQuality: 90, maxWidth: 2400, limit: 6);
    if (foto.isEmpty || !mounted) return;
    if (foto.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Pilih tepat 6 foto. Kamu memilih ${foto.length}.')));
      return;
    }
    setState(() => _baru = [for (final f in foto) f.path]);
  }

  @override
  List<Widget> isian(BuildContext context) {
    final ada = _baru.isNotEmpty || _tersimpan.isNotEmpty;
    return [
      const SizedBox(height: CiisJarak.md),
      if (ada)
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final f in _baru) ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(f), fit: BoxFit.cover)),
            if (_baru.isEmpty)
              for (final u in _tersimpan) ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(u, fit: BoxFit.cover)),
          ],
        ),
      const SizedBox(height: CiisJarak.sm),
      OutlinedButton.icon(
        onPressed: _pilihFoto,
        icon: const Icon(Ikon.foto, size: 18),
        label: Text(ada ? 'Ganti 6 foto' : 'Pilih 6 foto'),
      ),
      const SizedBox(height: CiisJarak.md),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _kamera,
        onChanged: (v) => setState(() => _kamera = v ?? false),
        title: const Text('Saya memakai kamera DSLR atau mirrorless milik sendiri'),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _setuju,
        onChanged: (v) => setState(() => _setuju = v ?? false),
        title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'Saya setuju dengan '),
              TextSpan(
                text: 'Syarat Mitra Fotografer',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

/// Status setelah dikirim: diperiksa, perlu perbaikan, atau disetujui (layar M023, M025, M026).
class LayarStatusPengajuan extends ConsumerWidget {
  const LayarStatusPengajuan({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teks = Theme.of(context).textTheme;
    final draf = ref.watch(drafProvider);
    return Scaffold(
      bottomNavigationBar: draf.value?['status'] == 'perlu_perbaikan' ? const BilahBawah(child: _TombolKirimUlang()) : null,
      body: SafeArea(
        child: draf.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) =>
              _Gagal(pesan: e is GalatApi ? e.pesan : 'Ada gangguan.', ulangi: () => ref.read(drafProvider.notifier).muatUlang()),
          data: (d) {
            final status = d['status'] as String;
            final catatan = (d['review_notes'] as Map?) ?? {};
            if (status == 'perlu_perbaikan') {
              return ListView(
                padding: const EdgeInsets.all(CiisJarak.tepiLayar),
                children: [
                  Text('Perbaiki pengajuan', style: teks.headlineMedium),
                  const SizedBox(height: CiisJarak.sm),
                  Text('Ubah bagian yang ditandai merah, lalu kirim ulang.', style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua)),
                  const SizedBox(height: CiisJarak.md),
                  for (var i = 0; i < 3; i++)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        catatan[_kunciBagian[i]] != null ? Ikon.peringatan : Icons.check_circle,
                        color: catatan[_kunciBagian[i]] != null ? CiisWarna.merah : CiisWarna.hijau,
                      ),
                      title: Text(_judulBagian[i], style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: catatan[_kunciBagian[i]] == null
                          ? null
                          : Text('${catatan[_kunciBagian[i]]}', style: const TextStyle(color: CiisWarna.merah)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/pengajuan/isi?langkah=$i&perbaiki=1'),
                    ),
                ],
              );
            }
            final menunggu = status == 'menunggu' || status == 'verifikasi_ulang';
            return Padding(
              padding: const EdgeInsets.all(CiisJarak.tepiLayar),
              child: Column(
                children: [
                  const Spacer(),
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: menunggu ? CiisWarna.kuningMuda : CiisWarna.hijauMuda,
                    child: Icon(
                      menunggu ? Icons.hourglass_top : Icons.verified,
                      size: 36,
                      color: menunggu ? CiisWarna.tinta : CiisWarna.hijau,
                    ),
                  ),
                  const SizedBox(height: CiisJarak.lg),
                  Text(
                    menunggu ? 'Pengajuanmu sedang diperiksa' : 'Selamat, kamu terverifikasi',
                    style: teks.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: CiisJarak.sm),
                  Text(
                    menunggu
                        ? 'Maksimal 2x24 jam. Kami kabari lewat notifikasi.'
                        : 'Tambahkan paket dan rekening supaya profilmu tampil di pencarian.',
                    style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: CiisJarak.lg),
                  if (menunggu)
                    for (final j in _judulBagian)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.check_circle, color: CiisWarna.hijau, size: 20),
                        title: Text(j),
                        trailing: Text('Terkirim', style: teks.bodySmall),
                      ),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () {
                      // Status di server bisa sudah berubah: muat ulang draf dan status akun bersamaan.
                      ref.invalidate(drafProvider);
                      ref.read(sesiProvider.notifier).muat();
                    },
                    child: Text(menunggu ? 'Periksa lagi' : 'Mulai'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Kirim ulang pengajuan setelah bagian yang ditolak diperbaiki (layar M025).
class _TombolKirimUlang extends ConsumerStatefulWidget {
  const _TombolKirimUlang();
  @override
  ConsumerState<_TombolKirimUlang> createState() => _TombolKirimUlangState();
}

class _TombolKirimUlangState extends ConsumerState<_TombolKirimUlang> {
  bool _memproses = false;

  Future<void> _kirim() async {
    setState(() => _memproses = true);
    try {
      ref.read(drafProvider.notifier).ganti(await ref.read(repoPengajuanProvider).kirim());
      await ref.read(sesiProvider.notifier).muat();
    } on GalatApi catch (g) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(g.pesan)));
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) => TombolUtama(label: 'Kirim ulang', memproses: _memproses, onPressed: _kirim);
}
