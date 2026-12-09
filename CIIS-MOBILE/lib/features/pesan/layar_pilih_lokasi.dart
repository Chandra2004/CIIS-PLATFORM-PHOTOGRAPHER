import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/lokasi.dart';
import '../../ui/ikon.dart';
import '../cari/widget_cari.dart';

typedef LokasiPeta = ({Titik titik, String teks, String? kota});

/// Pilih lokasi di peta (C042): geser peta sampai pin di titik acara, nama tempat tampil di bawah.
class LayarPilihLokasi extends StatefulWidget {
  const LayarPilihLokasi({super.key, this.awal});
  final Titik? awal;

  @override
  State<LayarPilihLokasi> createState() => _LayarPilihLokasiState();
}

class _LayarPilihLokasiState extends State<LayarPilihLokasi> {
  late Titik _titik = widget.awal ?? titikAwalKota;

  /// Posisi kamera terakhir saat digeser, dan titik tujuan cari/lokasi saya yang sedang dituju kamera.
  late Titik _kamera = _titik;
  Titik? _tujuan;
  GoogleMapController? _peta;
  ({String nama, String alamat, String? kota})? _alamat;
  bool _mencari = true;
  final _cari = TextEditingController();
  final _patokan = TextEditingController();

  @override
  void initState() {
    super.initState();
    _bacaAlamat();
  }

  @override
  void dispose() {
    _cari.dispose();
    _patokan.dispose();
    super.dispose();
  }

  int _permintaan = 0;

  Future<void> _bacaAlamat() async {
    final nomor = ++_permintaan;
    setState(() => _mencari = true);
    final a = await alamatTitik(_titik);
    // Hanya hasil permintaan terakhir yang dipakai (peta bisa digeser lagi saat alamat masih dicari).
    if (!mounted || nomor != _permintaan) return;
    setState(() {
      _alamat = a;
      _mencari = false;
    });
  }

  /// Pindah ke titik hasil cari atau lokasi HP. Titik dan alamat langsung diisi, tidak menunggu kamera selesai bergerak.
  Future<void> _ke(Titik t) async {
    _tujuan = t;
    _titik = t;
    _bacaAlamat();
    await _peta?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(t.lat, t.lng), 16));
  }

  Future<void> _cariKata(String kata) async {
    if (kata.trim().length < 3) return;
    FocusScope.of(context).unfocus();
    final t = await cariTempat(kata.trim());
    if (!mounted) return;
    t == null ? tampilPesan(context, 'Tempat tidak ditemukan. Coba nama lain atau geser peta.') : await _ke(t);
  }

  Future<void> _lokasiSaya() async {
    final t = await lokasiSekarang();
    if (!mounted) return;
    t == null ? tampilPesan(context, 'Nyalakan lokasi dan izinkan Ciis untuk memakai lokasimu.') : await _ke(t);
  }

  void _pakai() {
    final a = _alamat;
    final dasar = a == null ? 'Titik di peta' : [a.nama, a.alamat].where((s) => s.isNotEmpty).join(', ');
    final patokan = _patokan.text.trim();
    Navigator.pop<LokasiPeta>(context, (titik: _titik, teks: patokan.isEmpty ? dasar : '$dasar ($patokan)', kota: a?.kota));
  }

  @override
  Widget build(BuildContext context) {
    final a = _alamat;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(target: LatLng(_titik.lat, _titik.lng), zoom: 15),
                  onMapCreated: (c) => _peta = c,
                  onCameraMove: (p) => _kamera = (lat: p.target.latitude, lng: p.target.longitude),
                  onCameraIdle: () {
                    _titik = _tujuan ?? _kamera;
                    _tujuan = null;
                    _bacaAlamat();
                  },
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                ),
                // Pin tetap di tengah; ujung bawahnya menunjuk titik yang dipilih.
                const IgnorePointer(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 40),
                    child: Icon(Ikon.pinPenuh, size: 40, color: CiisWarna.tinta),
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
                          _TombolBulat(ikon: Ikon.panahKiri, label: 'Kembali', onTap: () => Navigator.pop(context)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Material(
                              color: CiisWarna.latar,
                              elevation: 2,
                              shadowColor: CiisWarna.tinta.withValues(alpha: 0.2),
                              shape: const StadiumBorder(side: BorderSide(color: CiisWarna.garis)),
                              child: TextField(
                                controller: _cari,
                                textInputAction: TextInputAction.search,
                                onSubmitted: _cariKata,
                                decoration: const InputDecoration(
                                  hintText: 'Cari tempat atau alamat',
                                  prefixIcon: Icon(Ikon.cari, size: 20),
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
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
                  right: CiisJarak.tepiLayar,
                  bottom: 16,
                  child: _TombolBulat(ikon: Ikon.bidik, label: 'Pakai lokasi sekarang', onTap: _lokasiSaya),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: CiisWarna.latar,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 20, CiisJarak.tepiLayar, 16 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Geser peta', style: gaya(12, FontWeight.w700, warna: CiisWarna.teksKedua)),
                const SizedBox(height: 8),
                Text(
                  _mencari ? 'Mencari alamat…' : (a?.nama ?? 'Titik di peta'),
                  style: gaya(17, FontWeight.w900),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _mencari ? ' ' : ((a?.alamat ?? '').isEmpty ? 'Alamat belum terbaca. Tambahkan patokan di bawah.' : a!.alamat),
                  style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 16),
                Text('Patokan (opsional)', style: gaya(13.5, FontWeight.w800)),
                const SizedBox(height: 8),
                TextField(
                  controller: _patokan,
                  maxLength: 80,
                  decoration: const InputDecoration(hintText: 'Dekat air mancur, pintu utara', counterText: ''),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _mencari ? null : _pakai, child: const Text('Pakai lokasi ini')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TombolBulat extends StatelessWidget {
  const _TombolBulat({required this.ikon, required this.label, required this.onTap});
  final IconData ikon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: CiisWarna.latar,
    shape: const CircleBorder(),
    elevation: 2,
    shadowColor: CiisWarna.tinta.withValues(alpha: 0.2),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: SizedBox(width: 46, height: 46, child: Icon(ikon, size: 22, semanticLabel: label)),
    ),
  );
}

/// Lokasi di luar kota layanan fotografer (C136).
class LayarLokasiBelumTerjangkau extends StatelessWidget {
  const LayarLokasiBelumTerjangkau({super.key, required this.namaFotografer, required this.kota});
  final String namaFotografer;
  final List<String> kota;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pilih lokasi')),
    body: KeadaanLayar(
      ikon: Ikon.peta,
      judul: 'Lokasi belum terjangkau',
      isi: '$namaFotografer hanya melayani ${_gabung(kota)}. Pilih lokasi acara di kota itu atau cari fotografer lain.',
      tombol: 'Ganti lokasi',
      onTombol: () => Navigator.pop(context, true),
      tautan: 'Cari fotografer di kota itu',
      onTautan: () => Navigator.pop(context, false),
    ),
  );

  static String _gabung(List<String> k) =>
      k.isEmpty ? 'kota tertentu' : (k.length == 1 ? k.first : '${k.sublist(0, k.length - 1).join(', ')} dan ${k.last}');
}
