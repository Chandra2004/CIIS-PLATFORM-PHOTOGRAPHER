import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/galat.dart';
import '../../ui/ikon.dart';
import '../../ui/komponen.dart';
import '../cari/widget_cari.dart';
import 'layar_mitra.dart';

/// Balasan otomatis saat Offline atau Istirahat (M213, ALUR 4.1a). Pengaturannya Tahap 1;
/// kiriman ke chat pelanggan menyusul bersama fitur chat (Tahap 2).
class LayarBalasanOtomatis extends ConsumerStatefulWidget {
  const LayarBalasanOtomatis({super.key});
  @override
  ConsumerState<LayarBalasanOtomatis> createState() => _LayarBalasanOtomatisState();
}

class _LayarBalasanOtomatisState extends ConsumerState<LayarBalasanOtomatis> {
  static const _batas = 300;
  final _isi = TextEditingController();
  bool _nyala = true;
  bool _terisi = false;
  bool _memproses = false;

  @override
  void initState() {
    super.initState();
    _isi.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _isi.dispose();
    super.dispose();
  }

  Future<void> _simpan(BerandaMitra b) async {
    final teks = _isi.text.trim();
    if (teks.isEmpty) return tampilPesan(context, 'Isi pesannya dulu.');
    setState(() => _memproses = true);
    try {
      await ref.read(repoMitraProvider).simpanBalasanOtomatis(online: b.online, nyala: _nyala, isi: teks);
      ref.invalidate(berandaMitraProvider);
      if (!mounted) return;
      tampilPesan(context, 'Balasan otomatis disimpan.');
      context.pop();
    } on GalatApi catch (g) {
      if (mounted) tampilPesan(context, g.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final beranda = ref.watch(berandaMitraProvider);
    final b = beranda.value;
    if (b != null && !_terisi) {
      _terisi = true;
      _nyala = b.balasanOtomatisNyala;
      _isi.text = b.balasanOtomatis;
    }
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Balasan otomatis'),
            Text('Saat Offline atau Istirahat', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
          ],
        ),
      ),
      bottomNavigationBar: b == null
          ? null
          : BilahBawah(child: TombolUtama(label: 'Simpan', memproses: _memproses, onPressed: () => _simpan(b))),
      body: b == null
          ? (beranda.hasError
                ? keadaanGagal(beranda.error!, () => ref.invalidate(berandaMitraProvider))
                : const Center(child: CircularProgressIndicator()))
          : ListView(
              padding: const EdgeInsets.all(CiisJarak.tepiLayar),
              children: [
                Material(
                  color: CiisWarna.latar,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                    side: const BorderSide(color: CiisWarna.garis),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                    onTap: () => setState(() => _nyala = !_nyala),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Kirim balasan otomatis', style: gaya(15.5, FontWeight.w800)),
                                Text(
                                  'Pelanggan tahu kamu sedang tidak aktif',
                                  style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                                ),
                              ],
                            ),
                          ),
                          Switch(value: _nyala, onChanged: (v) => setState(() => _nyala = v)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: CiisJarak.lg),
                Text('Pesan', style: gaya(14, FontWeight.w800)),
                const SizedBox(height: CiisJarak.sm),
                TextField(
                  controller: _isi,
                  enabled: _nyala,
                  minLines: 3,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [LengthLimitingTextInputFormatter(_batas)],
                  decoration: const InputDecoration(hintText: 'Tulis pesan untuk pelanggan'),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${_isi.text.length} / $_batas',
                    style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                  ),
                ),
                if (_nyala && _isi.text.trim().isNotEmpty) ...[
                  const SizedBox(height: CiisJarak.md),
                  Text('Pratinjau di chat pelanggan', style: gaya(14, FontWeight.w800)),
                  const SizedBox(height: CiisJarak.sm),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: CiisWarna.permukaanHalus,
                      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                    ),
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 290),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: CiisWarna.latar,
                          borderRadius: BorderRadius.circular(CiisSudut.isian),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_isi.text.trim(), style: gaya(14, FontWeight.w600)),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Ikon.obrolanTeks, size: 13, color: CiisWarna.teksKedua),
                                const SizedBox(width: 4),
                                Text('Balasan otomatis', style: gaya(11.5, FontWeight.w700, warna: CiisWarna.teksKedua)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: CiisJarak.md),
                const KotakInfo('Dikirim sekali ke tiap pelanggan dalam 12 jam. Tidak dikirim saat kamu Online.'),
              ],
            ),
    );
  }
}
