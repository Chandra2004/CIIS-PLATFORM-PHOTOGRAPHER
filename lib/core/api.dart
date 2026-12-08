import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/flavor.dart';
import 'galat.dart';
import 'penyimpanan.dart';

/// Klien HTTP ke API Ciis (API.md bagian 1). Token dan header aplikasi dipasang otomatis.
final apiProvider = Provider<Dio>((ref) {
  final penyimpanan = ref.read(penyimpananProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: KonfigurasiFlavor.aktif.alamatApi,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json', 'X-Ciis-App': KonfigurasiFlavor.aktif.flavor.name, 'X-App-Version': '1.0.0'},
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (opsi, lanjut) async {
        final token = await penyimpanan.token();
        if (token != null) opsi.headers['Authorization'] = 'Bearer $token';
        lanjut.next(opsi);
      },
      onError: (e, lanjut) => lanjut.reject(e.copyWith(error: ubahGalat(e))),
    ),
  );
  return dio;
});

/// Ubah DioException menjadi GalatApi dengan kalimat yang bisa langsung ditampilkan.
GalatApi ubahGalat(DioException e) {
  final isi = e.response?.data;
  if (isi is Map && isi['error'] is Map) {
    final galat = Map<String, dynamic>.from(isi['error'] as Map);
    return GalatApi(
      galat['code'] as String? ?? 'galat',
      galat['message'] as String? ?? 'Ada gangguan. Coba lagi sebentar lagi.',
      data: galat,
    );
  }
  if (e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout) {
    return const GalatApi('tanpa_koneksi', 'Tidak ada koneksi. Periksa internetmu lalu coba lagi.');
  }
  return const GalatApi('gangguan', 'Ada gangguan. Coba lagi sebentar lagi.');
}

/// Jalankan permintaan dan kembalikan isi "data", atau lempar GalatApi.
Future<Map<String, dynamic>> minta(Future<Response<dynamic>> Function() kirim) async {
  try {
    final jawaban = await kirim();
    return Map<String, dynamic>.from((jawaban.data as Map)['data'] as Map);
  } on DioException catch (e) {
    throw e.error is GalatApi ? e.error! as GalatApi : ubahGalat(e);
  }
}

/// Seperti [minta], tetapi mengembalikan seluruh isi jawaban (misalnya data berupa daftar, meta, featured).
Future<Map<String, dynamic>> mintaUtuh(Future<Response<dynamic>> Function() kirim) async {
  try {
    final jawaban = await kirim();
    return Map<String, dynamic>.from(jawaban.data as Map);
  } on DioException catch (e) {
    throw e.error is GalatApi ? e.error! as GalatApi : ubahGalat(e);
  }
}

/// Alamat gambar dari server memakai host APP_URL (misalnya localhost). Samakan dengan host API yang dipakai aplikasi,
/// supaya emulator (10.0.2.2) dan HP sungguhan bisa memuat gambar.
String urlGambar(String url) {
  final gambar = Uri.parse(url);
  final api = Uri.parse(KonfigurasiFlavor.aktif.alamatApi);
  return gambar.replace(scheme: api.scheme, host: api.host, port: api.port).toString();
}
