import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Token dan sidik perangkat disimpan terenkripsi (ARCHITECTURE bagian 4).
final penyimpananProvider = Provider<Penyimpanan>((ref) => Penyimpanan(const FlutterSecureStorage()));

class Penyimpanan {
  Penyimpanan(this._aman);

  final FlutterSecureStorage _aman;
  static const _kunciToken = 'token';
  static const _kunciSidik = 'sidik_perangkat';

  Future<String?> token() => _aman.read(key: _kunciToken);
  Future<void> simpanToken(String token) => _aman.write(key: _kunciToken, value: token);
  Future<void> hapusToken() => _aman.delete(key: _kunciToken);

  /// Penanda sekali tampil (layar pengenalan, tur singkat). Tidak rahasia, tapi disimpan di tempat yang sama.
  Future<bool> tanda(String kunci) async => await _aman.read(key: 'tanda_$kunci') == '1';
  Future<void> pasangTanda(String kunci) => _aman.write(key: 'tanda_$kunci', value: '1');

  /// Penanda acak per pemasangan aplikasi, untuk batas permintaan OTP per HP.
  Future<String> sidikPerangkat() async {
    final ada = await _aman.read(key: _kunciSidik);
    if (ada != null) return ada;
    final acak = Random.secure();
    final baru = List.generate(16, (_) => acak.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await _aman.write(key: _kunciSidik, value: baru);
    return baru;
  }
}
