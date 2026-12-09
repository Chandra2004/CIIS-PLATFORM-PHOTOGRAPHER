import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api.dart';

/// Draf pengajuan apa adanya dari GET /mitra/application (API.md bagian 8).
typedef Draf = Map<String, dynamic>;

final repoPengajuanProvider = Provider<RepoPengajuan>((ref) => RepoPengajuan(ref));

class RepoPengajuan {
  RepoPengajuan(this._ref);
  final Ref _ref;

  Dio get _api => _ref.read(apiProvider);

  Future<Draf> ambil() => minta(() => _api.get('/mitra/application'));

  /// Langkah 1: data diri dan layanan.
  Future<Draf> dataDiri({
    required String namaKtp,
    required int kotaId,
    required int kecamatanId,
    required List<int> kategori,
    String? instagram,
  }) => minta(
    () => _api.put(
      '/mitra/application/basics',
      data: {
        'ktp_name': namaKtp,
        'home_city_id': kotaId,
        'district_id': kecamatanId,
        'category_ids': kategori,
        if (instagram != null && instagram.isNotEmpty) 'instagram': instagram,
      },
    ),
  );

  /// Langkah 2: NIK, foto KTP, dan selfie yang lolos cek wajah.
  Future<Draf> identitas({required String nik, String? fotoKtp, String? selfie, bool lolosCekWajah = false}) => minta(
    () async => _api.post(
      '/mitra/application/identity',
      data: FormData.fromMap({
        if (nik.isNotEmpty) 'nik': nik,
        if (fotoKtp != null) 'ktp_photo': await MultipartFile.fromFile(fotoKtp, filename: 'ktp.jpg'),
        if (selfie != null) 'selfie': await MultipartFile.fromFile(selfie, filename: 'selfie.jpg'),
        'liveness_passed': lolosCekWajah ? 1 : 0,
      }),
    ),
  );

  /// Langkah 3: tepat 6 foto JPG, disimpan sebagai album "Karya terbaik".
  Future<Draf> portofolio(List<String> berkas) => minta(
    () async => _api.post(
      '/mitra/application/portfolio',
      data: FormData.fromMap({
        'photos[]': [for (final (i, b) in berkas.indexed) await MultipartFile.fromFile(b, filename: 'karya-${i + 1}.jpg')],
      }),
    ),
  );

  /// Kirim pengajuan; kedua centang (kamera milik sendiri dan Syarat Mitra) sudah diperiksa di langkah 3.
  Future<Draf> kirim() => minta(() => _api.post('/mitra/application/submit', data: {'agree_terms': true, 'own_camera': true}));
}

/// Draf yang sedang dibuka. Setiap langkah yang tersimpan mengganti isinya dengan balasan server.
final drafProvider = AsyncNotifierProvider<DrafNotifier, Draf>(DrafNotifier.new);

class DrafNotifier extends AsyncNotifier<Draf> {
  @override
  Future<Draf> build() => ref.read(repoPengajuanProvider).ambil();

  void ganti(Draf baru) => state = AsyncData(baru);

  Future<void> muatUlang() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(repoPengajuanProvider).ambil());
  }
}
