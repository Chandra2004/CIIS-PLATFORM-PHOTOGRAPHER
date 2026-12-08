import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api.dart';
import '../../core/penyimpanan.dart';
import 'pengguna.dart';

final repoAuthProvider = Provider<RepoAuth>((ref) => RepoAuth(ref));

/// Hasil permintaan kode: kapan kode habis dan kapan boleh kirim ulang.
class InfoKode {
  const InfoKode({required this.saluran, required this.berlakuSampai, required this.kirimUlangSetelah});
  final String saluran;
  final DateTime berlakuSampai;
  final DateTime kirimUlangSetelah;
}

/// Panggilan API masuk (API.md bagian 2).
class RepoAuth {
  RepoAuth(this._ref);
  final Ref _ref;

  Future<InfoKode> mintaKode(String nomor, {String saluran = 'whatsapp'}) async {
    final sidik = await _ref.read(penyimpananProvider).sidikPerangkat();
    final d = await minta(
      () => _ref.read(apiProvider).post('/auth/otp', data: {'phone': nomor, 'channel': saluran, 'device_fingerprint': sidik}),
    );
    return InfoKode(
      saluran: d['channel'] as String,
      berlakuSampai: DateTime.parse(d['expires_at'] as String),
      kirimUlangSetelah: DateTime.parse(d['resend_at'] as String),
    );
  }

  /// Kode benar: token disimpan. Balasan berisi akun dan apakah perlu Lengkapi profil.
  Future<({Pengguna pengguna, bool baru})> verifikasi(String nomor, String kode) async {
    final d = await minta(
      () async => _ref.read(apiProvider).post('/auth/verify', data: {'phone': nomor, 'code': kode, 'device_name': await _namaPerangkat()}),
    );
    await _ref.read(penyimpananProvider).simpanToken(d['token'] as String);
    return (pengguna: Pengguna.dariJson(Map<String, dynamic>.from(d['user'] as Map)), baru: d['is_new'] as bool);
  }

  Future<Pengguna> saya() async => Pengguna.dariJson(await minta(() => _ref.read(apiProvider).get('/me')));

  Future<Pengguna> lengkapiProfil(String nama, String email) async =>
      Pengguna.dariJson(await minta(() => _ref.read(apiProvider).put('/me', data: {'name': nama, 'email': email})));

  Future<void> keluar() async {
    try {
      await minta(() => _ref.read(apiProvider).post('/auth/logout'));
    } finally {
      await _ref.read(penyimpananProvider).hapusToken();
    }
  }

  Future<String> _namaPerangkat() async {
    final info = await DeviceInfoPlugin().androidInfo;
    return '${info.manufacturer} ${info.model}'.trim();
  }
}
