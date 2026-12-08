import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/galat.dart';
import '../../ui/ikon.dart';
import '../../ui/komponen.dart';
import '../cari/model_cari.dart';
import '../cari/widget_cari.dart';
import '../pengajuan/repo_pengajuan.dart';
import '../pesan/layar_isi_pesanan.dart';

/// Paket per kategori milik fotografer (API.md bagian 8, /mitra/packages).
typedef KategoriPaket = ({int id, String nama, int minJam, List<Paket> paket});

final paketMitraProvider = FutureProvider.autoDispose<List<KategoriPaket>>((ref) async {
  // Balasan berupa daftar, jadi pakai mintaUtuh (minta hanya untuk data berbentuk objek).
  final d = await mintaUtuh(() => ref.read(apiProvider).get('/mitra/packages'));
  return [
    for (final k in d['data'] as List)
      (
        id: k['category_id'] as int,
        nama: k['category'] as String,
        minJam: k['min_duration_hours'] as int,
        paket: [for (final p in k['packages'] as List) Paket.dariJson(p as Map<String, dynamic>)],
      ),
  ];
});

/// Kartu Siap terima pesanan di beranda Mitra setelah pengajuan disetujui (ALUR 4.1a).
/// Paket dan rekening wajib sebelum boleh Online; sisanya saran.
class KartuSiapTerima extends ConsumerWidget {
  const KartuSiapTerima({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(drafProvider).value;
    final daftar = (d?['checklist'] as List?)?.cast<Map>();
    if (daftar == null || d!['is_listed'] == true) return const SizedBox.shrink();
    final selesai = daftar.where((x) => x['done'] == true).length;
    const rute = {'paket': '/mitra/paket', 'rekening': '/mitra/rekening'};
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        border: Border.all(color: CiisWarna.garis),
        borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Siap terima pesanan', style: gayaJudul(19)),
          const SizedBox(height: 4),
          Text(
            '$selesai dari ${daftar.length} selesai. Paket dan rekening wajib supaya profilmu tampil di pencarian.',
            style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
          ),
          const SizedBox(height: 8),
          for (final x in daftar)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(
                x['done'] == true ? Icons.check_circle : Icons.radio_button_unchecked,
                color: x['done'] == true ? CiisWarna.hijau : CiisWarna.teksKedua,
              ),
              title: Text(x['label'] as String, style: gaya(14.5, FontWeight.w800)),
              subtitle: Text(
                switch (x['level']) {
                  'wajib' => 'Wajib',
                  'disarankan' => 'Disarankan',
                  _ => 'Opsional',
                },
                style: gaya(12, FontWeight.w600, warna: x['level'] == 'wajib' ? CiisWarna.merah : CiisWarna.teksKedua),
              ),
              trailing: rute[x['key']] == null ? null : const Icon(Icons.chevron_right),
              onTap: rute[x['key']] == null
                  ? null
                  : () async {
                      await context.push(rute[x['key']]!);
                      ref.invalidate(drafProvider);
                    },
            ),
        ],
      ),
    );
  }
}

/// Daftar paket per kategori: tambah, ubah, aktif/nonaktif, hapus. Maksimal 3 paket aktif per kategori.
class LayarPaketMitra extends ConsumerWidget {
  const LayarPaketMitra({super.key});

  Future<void> _jalankan(BuildContext context, WidgetRef ref, Future<void> Function() aksi) async {
    try {
      await aksi();
      ref.invalidate(paketMitraProvider);
    } on GalatApi catch (g) {
      if (context.mounted) tampilPesan(context, g.pesan);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(paketMitraProvider);
    final api = ref.read(apiProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Paket')),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => keadaanGagal(e, () => ref.invalidate(paketMitraProvider)),
        data: (daftar) => ListView(
          padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, CiisJarak.md, CiisJarak.tepiLayar, CiisJarak.xl),
          children: [
            Text(
              'Buat paket untuk tiap kategori yang kamu layani. Pelanggan memilih paket saat memesan.',
              style: gaya(13.5, FontWeight.w600, warna: CiisWarna.teksKedua),
            ),
            for (final k in daftar) ...[
              const SizedBox(height: CiisJarak.lg),
              Row(
                children: [
                  Expanded(child: Text(k.nama, style: gayaJudul(19))),
                  Text('Minimal ${k.minJam} jam', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
                ],
              ),
              const SizedBox(height: 8),
              for (final p in k.paket) ...[
                Opacity(
                  opacity: p.aktif ? 1 : 0.5,
                  child: KartuPaket(
                    paket: p,
                    onTap: () async {
                      if (await _bukaForm(context, k, p) == true) ref.invalidate(paketMitraProvider);
                    },
                    aksi: PopupMenuButton<String>(
                      tooltip: 'Pilihan paket',
                      onSelected: (v) => _jalankan(
                        context,
                        ref,
                        () => v == 'hapus'
                            ? minta(() => api.delete('/mitra/packages/${p.id}'))
                            : minta(() => api.put('/mitra/packages/${p.id}', data: {'is_active': !p.aktif})),
                      ),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'aktif', child: Text(p.aktif ? 'Nonaktifkan' : 'Aktifkan')),
                        const PopupMenuItem(value: 'hapus', child: Text('Hapus')),
                      ],
                    ),
                  ),
                ),
                if (p.diperiksa)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Harga di luar kisaran wajar, sedang diperiksa admin.',
                      style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua),
                    ),
                  ),
                if (p.mintaUbah != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Admin minta paket ini diubah${p.mintaUbah!.isEmpty ? '.' : ': ${p.mintaUbah}'}',
                      style: gaya(12, FontWeight.w600, warna: CiisWarna.merah),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              if (k.paket.where((p) => p.aktif).length < 3)
                OutlinedButton.icon(
                  onPressed: () async {
                    if (await _bukaForm(context, k, null) == true) ref.invalidate(paketMitraProvider);
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah paket'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<bool?> _bukaForm(BuildContext context, KategoriPaket k, Paket? p) => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _LembarPaket(kategori: k, paket: p),
  );
}

class _LembarPaket extends ConsumerStatefulWidget {
  const _LembarPaket({required this.kategori, this.paket});
  final KategoriPaket kategori;
  final Paket? paket;
  @override
  ConsumerState<_LembarPaket> createState() => _LembarPaketState();
}

class _LembarPaketState extends ConsumerState<_LembarPaket> {
  late final _nama = TextEditingController(text: widget.paket?.nama);
  late final _harga = TextEditingController(text: widget.paket?.harga.toString());
  late final _edit = TextEditingController(text: (widget.paket?.fotoEdit ?? 15 * widget.kategori.minJam).toString());
  late final _ket = TextEditingController(text: widget.paket?.keterangan);
  late int _jam = widget.paket?.jam ?? widget.kategori.minJam;
  String? _saran;
  bool _memproses = false;

  @override
  void initState() {
    super.initState();
    minta(() => ref.read(apiProvider).get('/mitra/packages/price-guide', queryParameters: {'category_id': widget.kategori.id}))
        .then((d) {
          final bawah = d['price_low'], atas = d['price_high'], rata = d['city_average'];
          if (!mounted || bawah == null) return;
          setState(
            () => _saran = 'Kisaran wajar ${rupiah(bawah as int)} sampai ${rupiah(atas as int)}'
                '${rata == null ? '' : '. Rata-rata di ${d['city']}: ${rupiah(rata as int)}'}.',
          );
        })
        .catchError((_) {});
  }

  Future<void> _simpan() async {
    setState(() => _memproses = true);
    final isi = {
      'category_id': widget.kategori.id,
      'name': _nama.text.trim(),
      'price': int.tryParse(_harga.text) ?? 0,
      'duration_hours': _jam,
      'edit_count': int.tryParse(_edit.text) ?? 0,
      'note': _ket.text.trim().isEmpty ? null : _ket.text.trim(),
    };
    final api = ref.read(apiProvider);
    try {
      await minta(() => widget.paket == null ? api.post('/mitra/packages', data: isi) : api.put('/mitra/packages/${widget.paket!.id}', data: isi));
      if (mounted) Navigator.pop(context, true);
    } on GalatApi catch (g) {
      if (mounted) tampilPesan(context, g.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, MediaQuery.viewInsetsOf(context).bottom + CiisJarak.lg),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.paket == null ? 'Paket ${widget.kategori.nama}' : 'Ubah paket', style: gayaJudul(20)),
          const SizedBox(height: CiisJarak.md),
          TextField(
            controller: _nama,
            maxLength: 30,
            decoration: const InputDecoration(labelText: 'Nama paket', hintText: 'Contoh: Wisuda Kampus'),
          ),
          TextField(
            controller: _harga,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: 'Harga', prefixText: 'Rp', helperText: _saran, helperMaxLines: 2),
          ),
          const SizedBox(height: CiisJarak.md),
          Row(
            children: [
              Expanded(child: Text('Durasi', style: gaya(14.5, FontWeight.w800))),
              IconButton(
                tooltip: 'Kurangi',
                onPressed: _jam > widget.kategori.minJam ? () => setState(() => _jam--) : null,
                icon: const Icon(Icons.remove),
              ),
              Text('$_jam jam', style: gaya(15, FontWeight.w800)),
              IconButton(tooltip: 'Tambah', onPressed: _jam < 8 ? () => setState(() => _jam++) : null, icon: const Icon(Icons.add)),
            ],
          ),
          TextField(
            controller: _edit,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: 'Jumlah foto edit', helperText: 'Minimal ${15 * _jam} foto untuk $_jam jam.'),
          ),
          const SizedBox(height: CiisJarak.sm),
          TextField(
            controller: _ket,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'Keterangan (opsional)', hintText: 'Contoh: 2 lokasi'),
          ),
          const SizedBox(height: CiisJarak.sm),
          TombolUtama(label: 'Simpan paket', memproses: _memproses, onPressed: _simpan),
        ],
      ),
    ),
  );
}

const _bank = ['BCA', 'BNI', 'BRI', 'Mandiri', 'BSI', 'CIMB Niaga', 'Permata', 'Bank Jago', 'SeaBank'];

/// Rekening pencairan. Nama pemilik harus sama dengan nama di KTP.
class LayarRekening extends ConsumerStatefulWidget {
  const LayarRekening({super.key});
  @override
  ConsumerState<LayarRekening> createState() => _LayarRekeningState();
}

class _LayarRekeningState extends ConsumerState<LayarRekening> {
  late final Map _d = (ref.read(drafProvider).value?['bank'] as Map?) ?? const {};
  String? _kodeBank;
  final _nomor = TextEditingController();
  late final _nama = TextEditingController(
    text: (_d['holder_name'] ?? (ref.read(drafProvider).value?['basics'] as Map?)?['ktp_name']) as String?,
  );
  String? _salahNama;
  bool _memproses = false;

  Future<void> _simpan() async {
    if (_kodeBank == null || _nomor.text.isEmpty) return tampilPesan(context, 'Pilih bank dan isi nomor rekening.');
    setState(() {
      _memproses = true;
      _salahNama = null;
    });
    try {
      final baru = await minta(
        () => ref.read(apiProvider).put('/mitra/bank', data: {'bank_code': _kodeBank, 'account_number': _nomor.text, 'holder_name': _nama.text.trim()}),
      );
      ref.read(drafProvider.notifier).ganti(baru);
      if (mounted) context.pop();
    } on GalatApi catch (g) {
      if (g.kode == 'nama_rekening_tidak_sama') setState(() => _salahNama = g.pesan);
      if (mounted) tampilPesan(context, g.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rekening')),
    bottomNavigationBar: BilahBawah(
      child: TombolUtama(label: 'Simpan rekening', memproses: _memproses, onPressed: _simpan),
    ),
    body: ListView(
      padding: const EdgeInsets.all(CiisJarak.tepiLayar),
      children: [
        if (_d['account_masked'] != null) ...[
          KotakInfo('Tersimpan: ${_d['account_masked']}'),
          const SizedBox(height: CiisJarak.md),
        ],
        DropdownButtonFormField<String>(
          initialValue: _kodeBank,
          isExpanded: true,
          hint: const Text('Pilih bank'),
          items: [for (final b in _bank) DropdownMenuItem(value: b, child: Text(b))],
          onChanged: (v) => setState(() => _kodeBank = v),
        ),
        const SizedBox(height: CiisJarak.md),
        TextField(
          controller: _nomor,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(20)],
          decoration: const InputDecoration(labelText: 'Nomor rekening'),
        ),
        const SizedBox(height: CiisJarak.md),
        TextField(
          controller: _nama,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: 'Nama pemilik', errorText: _salahNama, helperText: 'Harus sama dengan nama di KTP'),
        ),
        const SizedBox(height: CiisJarak.md),
        Row(
          children: [
            const Icon(Ikon.info, size: 16, color: CiisWarna.teksKedua),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Uang sesi cair ke rekening ini.', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
            ),
          ],
        ),
      ],
    ),
  );
}
