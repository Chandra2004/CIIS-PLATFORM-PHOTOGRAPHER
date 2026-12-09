import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart' show Locale;

typedef Titik = ({double lat, double lng});

/// Pusat Surabaya, kota pertama Ciis: titik awal peta kalau lokasi HP tidak dipakai.
const Titik titikAwalKota = (lat: -7.2575, lng: 112.7521);

/// Lokasi HP sekarang. Null kalau GPS mati atau izin ditolak (izin lokasi opsional, ALUR 3.5).
Future<Titik?> lokasiSekarang() async {
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  var izin = await Geolocator.checkPermission();
  if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
  if (izin == LocationPermission.denied || izin == LocationPermission.deniedForever) return null;
  final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium));
  return (lat: p.latitude, lng: p.longitude);
}

final _geocoder = Geocoding(locale: const Locale('id', 'ID'));

/// Nama tempat dan alamat titik ini dari Geocoder bawaan Android (tanpa kunci API, tanpa biaya).
Future<({String nama, String alamat, String? kota})?> alamatTitik(Titik t) async {
  try {
    final p = (await _geocoder.placemarkFromCoordinates(t.lat, t.lng)).firstOrNull;
    if (p == null) return null;
    final kota = (p.subAdministrativeArea ?? p.locality)?.replaceFirst(RegExp(r'^(Kota|Kabupaten) '), '');
    // Geocoder kadang memberi Plus Code ("PQR2+XRQ") atau alamat lengkap sebagai nama: dilewati.
    bool layak(String? x) => x != null && x.isNotEmpty && !x.contains('+') && !x.contains(',') && !RegExp(r'^\d').hasMatch(x);
    final bagian = [p.thoroughfare, p.subLocality, p.locality, kota].where(layak).cast<String>().toSet().toList();
    final nama = layak(p.name) ? p.name! : (bagian.firstOrNull ?? 'Titik di peta');
    return (nama: nama, alamat: bagian.where((b) => b != nama).join(', '), kota: kota);
  } catch (_) {
    return null;
  }
}

/// Titik dari nama tempat atau alamat yang diketik.
Future<Titik?> cariTempat(String kata) async {
  try {
    final l = (await _geocoder.locationFromAddress('$kata, Indonesia')).firstOrNull;
    return l == null ? null : (lat: l.latitude, lng: l.longitude);
  } catch (_) {
    return null;
  }
}
