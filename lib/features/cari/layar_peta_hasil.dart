import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/format.dart';
import '../../core/lokasi.dart';
import '../../ui/ikon.dart';
import 'model_cari.dart';
import 'repo_cari.dart';
import 'widget_cari.dart';

/// "Rp600rb" atau "Rp1,2jt" untuk pin harga.
String hargaPin(int h) => h >= 1000000 ? 'Rp${angkaKoma(h / 1000000).replaceAll(',0', '')}jt' : 'Rp${(h / 1000).round()}rb';

/// Hasil pencarian di peta (C189) dan memuatnya (C239): pin harga paket termurah, kartu muncul saat pin diketuk.
class LayarPetaHasil extends ConsumerStatefulWidget {
  const LayarPetaHasil({super.key});

  @override
  ConsumerState<LayarPetaHasil> createState() => _LayarPetaHasilState();
}

class _LayarPetaHasilState extends ConsumerState<LayarPetaHasil> {
  int? _terpilih;
  GoogleMapController? _peta;
  final _ikon = <String, BitmapDescriptor>{};

  /// Pin terakhir, supaya pin tidak hilang sebentar saat pin lain diketuk.
  Set<Marker> _terakhir = const {};

  /// Pin harga: pil putih, atau hitam untuk yang terpilih (seperti desain).
  Future<BitmapDescriptor> _pin(String label, bool aktif, double dpr) async {
    final kunci = '$label|$aktif';
    if (_ikon[kunci] case final b?) return b;
    final teks = TextPainter(
      text: TextSpan(text: label, style: gaya(13, FontWeight.w800, warna: aktif ? CiisWarna.diAtasTinta : CiisWarna.teksUtama)),
      textDirection: TextDirection.ltr,
    )..layout();
    final lebar = teks.width + 24, tinggi = teks.height + 12;
    final rekam = ui.PictureRecorder();
    final kanvas = Canvas(rekam)..scale(dpr);
    final bentuk = RRect.fromRectAndRadius(Rect.fromLTWH(1, 1, lebar, tinggi), Radius.circular(tinggi / 2));
    kanvas.drawRRect(bentuk.shift(const Offset(0, 1)), Paint()..color = CiisWarna.tinta.withValues(alpha: 0.15));
    kanvas.drawRRect(bentuk, Paint()..color = aktif ? CiisWarna.tinta : CiisWarna.latar);
    teks.paint(kanvas, Offset(13, 7));
    final gambar = await rekam.endRecording().toImage(((lebar + 2) * dpr).ceil(), ((tinggi + 3) * dpr).ceil());
    final png = await gambar.toByteData(format: ui.ImageByteFormat.png);
    return _ikon[kunci] = BitmapDescriptor.bytes(png!.buffer.asUint8List(), imagePixelRatio: dpr);
  }

  Future<Set<Marker>> _penanda(List<KartuFotografer> kartu, double dpr) async => {
    for (final k in kartu)
      Marker(
        markerId: MarkerId('${k.id}'),
        position: LatLng(k.lat!, k.lng!),
        icon: await _pin(hargaPin(k.harga), k.id == _terpilih, dpr),
        anchor: const Offset(0.5, 0.5),
        zIndexInt: k.id == _terpilih ? 1 : 0,
        consumeTapEvents: true,
        onTap: () => setState(() => _terpilih = k.id),
      ),
  };

  void _pas(List<KartuFotografer> kartu) {
    if (kartu.length < 2) return;
    final lat = kartu.map((k) => k.lat!), lng = kartu.map((k) => k.lng!);
    final batas = LatLngBounds(
      southwest: LatLng(lat.reduce((a, b) => a < b ? a : b), lng.reduce((a, b) => a < b ? a : b)),
      northeast: LatLng(lat.reduce((a, b) => a > b ? a : b), lng.reduce((a, b) => a > b ? a : b)),
    );
    _peta?.animateCamera(CameraUpdate.newLatLngBounds(batas, 64));
  }

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(filterCariProvider);
    final hasil = ref.watch(hasilCariProvider(f));
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final kartu = [...?hasil.value?.disorot, ...?hasil.value?.kartu].where((k) => k.lat != null).toList();
    final unik = {for (final k in kartu) k.id: k}.values.toList();
    final pilih = unik.where((k) => k.id == _terpilih).firstOrNull;
    final judul = [hasil.value?.judul, if (f.tanggal != null) tanggalSedang(f.tanggal!)].whereType<String>().join(', ');

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: hasil.isLoading
                ? const Berdenyut(child: ColoredBox(color: CiisWarna.skeleton))
                : FutureBuilder<Set<Marker>>(
                    future: _penanda(unik, dpr).then((m) => _terakhir = m),
                    builder: (_, s) => GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: unik.isEmpty ? LatLng(titikAwalKota.lat, titikAwalKota.lng) : LatLng(unik.first.lat!, unik.first.lng!),
                        zoom: 12,
                      ),
                      onMapCreated: (c) {
                        _peta = c;
                        _pas(unik);
                      },
                      onTap: (_) => setState(() => _terpilih = null),
                      markers: s.data ?? _terakhir,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      mapToolbarEnabled: false,
                    ),
                  ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, 0),
                child: Row(
                  children: [
                    Material(
                      color: CiisWarna.latar,
                      shape: const CircleBorder(),
                      elevation: 2,
                      child: IconButton(
                        onPressed: () => context.pop(),
                        icon: const Icon(Ikon.panahKiri, size: 20),
                        tooltip: 'Kembali',
                        style: IconButton.styleFrom(fixedSize: const Size(46, 46)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Material(
                        color: CiisWarna.latar,
                        elevation: 2,
                        shape: const StadiumBorder(),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          child: Text(
                            judul.isEmpty ? 'Mencari fotografer' : judul,
                            style: gaya(14, FontWeight.w800),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: CiisJarak.tepiLayar,
            right: CiisJarak.tepiLayar,
            bottom: 0,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (pilih != null) ...[_KartuPeta(pilih), const SizedBox(height: 16)],
                  if (!hasil.isLoading && unik.isEmpty) ...[
                    Material(
                      color: CiisWarna.latar,
                      shape: const StadiumBorder(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Text('Belum ada fotografer di peta untuk pencarian ini.', style: gaya(13, FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TombolPetaDaftar(peta: false, onTap: () => context.pop()),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol melayang hitam "Peta" di Hasil dan "Daftar" di Peta.
class TombolPetaDaftar extends StatelessWidget {
  const TombolPetaDaftar({super.key, required this.peta, required this.onTap});
  final bool peta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onTap,
    style: FilledButton.styleFrom(
      backgroundColor: CiisWarna.tinta,
      foregroundColor: CiisWarna.diAtasTinta,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 22),
      shape: const StadiumBorder(),
    ),
    icon: Icon(peta ? Ikon.peta : Ikon.daftar, size: 18),
    label: Text(peta ? 'Peta' : 'Daftar', style: gaya(15, FontWeight.w800, warna: CiisWarna.diAtasTinta)),
  );
}

/// Kartu fotografer yang pinnya diketuk.
class _KartuPeta extends StatelessWidget {
  const _KartuPeta(this.k);
  final KartuFotografer k;

  @override
  Widget build(BuildContext context) => Material(
    color: CiisWarna.latar,
    elevation: 3,
    shadowColor: CiisWarna.tinta.withValues(alpha: 0.2),
    borderRadius: BorderRadius.circular(CiisSudut.kartu),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/fotografer/${k.slug}'),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            FotoJaringan(k.sampul, radius: 14, lebar: 84, tinggi: 84),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(k.nama, style: gaya(15, FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Ikon.bintang, size: 14, color: CiisWarna.kuningTua),
                      const SizedBox(width: 4),
                      Text(k.jumlahUlasan == 0 ? 'Baru' : angkaKoma(k.rating), style: gaya(13, FontWeight.w800)),
                      if (k.jarakKm != null) Text(' · ±${k.jarakKm} km', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${k.labelHarga} · ', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                        TextSpan(text: rupiah(k.harga), style: gaya(14, FontWeight.w900)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Align(alignment: Alignment.topRight, child: TombolHati(k, ukuran: 32)),
          ],
        ),
      ),
    ),
  );
}
