import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../ui/ikon.dart';
import 'model_cari.dart';
import 'repo_cari.dart';
import 'widget_cari.dart';

/// Pilih fotografer untuk dibandingkan (C164): dari hasil pencarian yang sedang dibuka, 2 sampai 3 fotografer.
class LayarPilihBandingkan extends ConsumerStatefulWidget {
  const LayarPilihBandingkan({super.key});
  @override
  ConsumerState<LayarPilihBandingkan> createState() => _LayarPilihBandingkanState();
}

class _LayarPilihBandingkanState extends ConsumerState<LayarPilihBandingkan> {
  final _pilih = <int>[];

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(filterCariProvider);
    final hasil = ref.watch(hasilCariProvider(f));
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali'),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bandingkan', style: gaya(17, FontWeight.w900)),
            Text('Pilih 2 sampai 3 fotografer', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
          ],
        ),
      ),
      body: hasil.when(
        loading: () => const KerangkaDaftar(),
        error: (e, _) => keadaanGagal(e, () => ref.invalidate(hasilCariProvider(f))),
        data: (h) {
          final semua = [...h.disorot, ...h.kartu];
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, CiisJarak.lg),
            itemCount: semua.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final k = semua[i];
              final dipilih = _pilih.contains(k.id);
              return Material(
                color: CiisWarna.latar,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                  side: BorderSide(color: dipilih ? CiisWarna.tinta : CiisWarna.garis, width: dipilih ? 2 : 1),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                  onTap: () => setState(() {
                    if (dipilih) {
                      _pilih.remove(k.id);
                    } else if (_pilih.length < 3) {
                      _pilih.add(k.id);
                    } else {
                      tampilPesan(context, 'Maksimal 3 fotografer.');
                    }
                  }),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        FotoJaringan(k.sampul, radius: 12, lebar: 56, tinggi: 56),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(k.namaPendek, style: gaya(15.5, FontWeight.w800)),
                              Text(
                                '${k.hargaMulai ? 'mulai ' : ''}${rupiah(k.harga)}${k.jumlahUlasan > 0 ? ', ${angkaKoma(k.rating)}' : ''}',
                                style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                              ),
                            ],
                          ),
                        ),
                        Checkbox(value: dipilih, activeColor: CiisWarna.tinta, onChanged: (_) {}, semanticLabel: 'Pilih ${k.nama}'),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, 16),
          child: FilledButton(
            onPressed: _pilih.length < 2 ? null : () => context.push('/bandingkan?ids=${_pilih.join(',')}'),
            child: Text(_pilih.length < 2 ? 'Pilih minimal 2 fotografer' : 'Bandingkan ${_pilih.length} fotografer'),
          ),
        ),
      ),
    );
  }
}

typedef Banding = ({KartuFotografer kartu, String? kamera});

final _bandingProvider = FutureProvider.autoDispose.family<List<Banding>, String>((ref, ids) async {
  final f = ref.read(filterCariProvider);
  final d = await mintaUtuh(
    () => ref
        .read(apiProvider)
        .get(
          '/compare',
          queryParameters: {'ids': ids, if (f.tanggal != null) 'date': tanggalApi(f.tanggal!), 'photo_type_id': ?f.jenisFotoId},
        ),
  );
  return [
    for (final j in d['data'] as List)
      (kartu: KartuFotografer.dariJson(Map<String, dynamic>.from(j as Map)), kamera: j['camera'] as String?),
  ];
});

/// Bandingkan fotografer (C165): rating, harga, jarak, jam kosong, instant booking, dan kamera berdampingan.
class LayarBandingkan extends ConsumerWidget {
  const LayarBandingkan({super.key, required this.ids});
  final String ids;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(filterCariProvider);
    final data = ref.watch(_bandingProvider(ids));
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali'),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bandingkan', style: gaya(17, FontWeight.w900)),
            if (f.tanggal != null) Text(tanggalSedang(f.tanggal!), style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
          ],
        ),
      ),
      body: data.when(
        loading: () => const KerangkaDaftar(jumlah: 3),
        error: (e, _) => keadaanGagal(e, () => ref.invalidate(_bandingProvider(ids))),
        data: (d) {
          Widget baris(String label, String Function(Banding) isi, {bool tebalIsi = false}) => Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: CiisWarna.garis)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 78,
                  child: Text(label, style: gaya(12.5, FontWeight.w700, warna: CiisWarna.teksKedua)),
                ),
                for (final b in d)
                  Expanded(
                    child: Text(isi(b), textAlign: TextAlign.center, style: gaya(13, tebalIsi ? FontWeight.w900 : FontWeight.w700)),
                  ),
              ],
            ),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 4, CiisJarak.tepiLayar, CiisJarak.lg),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(width: 78),
                  for (final b in d)
                    Expanded(
                      child: Column(
                        children: [
                          FotoJaringan(b.kartu.sampul, radius: 14, lebar: 64, tinggi: 64),
                          const SizedBox(height: 8),
                          Text(b.kartu.namaPendek, textAlign: TextAlign.center, style: gaya(13, FontWeight.w900), maxLines: 2),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              baris('Rating', (b) => b.kartu.jumlahUlasan == 0 ? 'Baru' : '${angkaKoma(b.kartu.rating)} (${b.kartu.jumlahUlasan})'),
              baris('Paket', (b) => '${b.kartu.hargaMulai ? 'mulai ' : ''}${rupiah(b.kartu.harga)}', tebalIsi: true),
              baris('Jarak', (b) => b.kartu.jarakKm == null ? '-' : '±${b.kartu.jarakKm} km'),
              baris(
                'Jam kosong',
                (b) => f.tanggal == null ? '-' : (b.kartu.jamKosong.isEmpty ? 'Penuh' : b.kartu.jamKosong.take(3).map(jam).join(', ')),
              ),
              baris('Instant booking', (b) => b.kartu.instan ? 'Ya' : 'Tidak'),
              baris('Kamera', (b) => b.kamera ?? '-'),
              const SizedBox(height: 16),
              Row(
                children: [
                  const SizedBox(width: 78),
                  for (final (i, b) in d.indexed)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: i == 0
                            ? FilledButton(
                                onPressed: () => context.push('/fotografer/${b.kartu.slug}'),
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                                child: const Text('Pilih'),
                              )
                            : OutlinedButton(
                                onPressed: () => context.push('/fotografer/${b.kartu.slug}'),
                                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                                child: const Text('Pilih'),
                              ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
