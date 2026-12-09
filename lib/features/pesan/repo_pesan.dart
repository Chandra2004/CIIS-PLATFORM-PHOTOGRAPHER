import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/flavor.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../auth/sesi.dart';
import 'model_pesan.dart';

final repoPesanProvider = Provider<RepoPesan>((ref) => RepoPesan(ref));

/// Pemanggil API pesanan pelanggan (API.md bagian 4) dan pesanan Mitra (bagian 8).
class RepoPesan {
  RepoPesan(this._ref);
  final Ref _ref;
  Dio get _api => _ref.read(apiProvider);

  Future<List<String>> jamKosong(String slug, DateTime tanggal, int idPaket) async {
    final d = await mintaUtuh(
      () => _api.get('/photographers/$slug/slots', queryParameters: {'date': tanggalApi(tanggal), 'package_id': idPaket}),
    );
    return [for (final t in d['data'] as List) '$t'];
  }

  /// Apakah titik lokasi acara ada di kota layanan fotografer, dan kota apa saja yang dilayani.
  Future<({bool terjangkau, List<String> kota})> jangkauan(String slug, double lat, double lng) async {
    final d = await minta(() => _api.get('/photographers/$slug/reach', queryParameters: {'lat': lat, 'lng': lng}));
    return (terjangkau: d['reachable'] == true, kota: [for (final k in d['cities'] as List) '$k']);
  }

  Future<List<PilihanVoucher>> voucher(int idFotografer, int idPaket) async {
    final d = await mintaUtuh(
      () => _api.get('/vouchers/available', queryParameters: {'photographer_id': idFotografer, 'package_id': idPaket}),
    );
    return [for (final v in d['data'] as List) PilihanVoucher.dariJson(Map<String, dynamic>.from(v as Map))];
  }

  Future<({String kode, String label, int potongan})> cekVoucher(int idFotografer, int idPaket, String kode) async {
    final d = await minta(() => _api.post('/vouchers/check', data: {'photographer_id': idFotografer, 'package_id': idPaket, 'code': kode}));
    return (kode: d['code'] as String, label: d['label'] as String, potongan: d['discount'] as int);
  }

  Future<Rincian> hitung(IsianPesanan i) async => Rincian.dariJson(await minta(() => _api.post('/orders/quote', data: i.keJson())));

  Future<Pesanan> buat(IsianPesanan i, String metode) async {
    final d = await minta(() => _api.post('/orders', data: {...i.keJson(), 'payment_method': metode}));
    return Pesanan.dariJson(Map<String, dynamic>.from(d['order'] as Map));
  }

  /// Ganti metode: server membuat tagihan baru dan membatalkan yang lama.
  Future<Pesanan> gantiMetode(String kode, String metode) async {
    final d = await minta(() => _api.post('/orders/$kode/payment', data: {'payment_method': metode}));
    return Pesanan.dariJson(Map<String, dynamic>.from(d['order'] as Map));
  }

  Future<Pesanan> statusBayar(String kode) async => Pesanan.dariJson(await minta(() => _api.get('/orders/$kode/payment-status')));

  Future<Pesanan> batalkan(String kode) async => Pesanan.dariJson(await minta(() => _api.post('/orders/$kode/cancel')));

  Future<List<Pesanan>> daftar(String tab) async {
    final d = await mintaUtuh(() => _api.get('/orders', queryParameters: {'tab': tab}));
    return [for (final p in d['data'] as List) Pesanan.dariJson(Map<String, dynamic>.from(p as Map))];
  }
}

/// Buka halaman simulasi bayar server lokal (PAYMENT_DRIVER=palsu) di tab browser di dalam aplikasi.
Future<bool> bukaSimulasiBayar(String url) {
  final u = Uri.parse(url);
  // Simulasi lokal memakai alamat server (localhost); samakan dengan host API yang dipakai HP atau emulator.
  final lokal = u.host == 'localhost' || u.host == '127.0.0.1';
  final api = Uri.parse(KonfigurasiFlavor.aktif.alamatApi);
  final tujuan = lokal ? u.replace(scheme: api.scheme, host: api.host, port: api.port) : u;
  return launchUrl(tujuan, mode: LaunchMode.inAppBrowserView);
}

final daftarPesananProvider = FutureProvider.autoDispose.family<List<Pesanan>, String>((ref, tab) {
  final masuk = ref.watch(sesiProvider.select((s) => s.status)) == StatusSesi.masuk;
  return masuk ? ref.read(repoPesanProvider).daftar(tab) : Future.value(const []);
});
