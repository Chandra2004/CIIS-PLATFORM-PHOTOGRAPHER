import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/api.dart';
import '../../core/galat.dart';
import '../../core/penyimpanan.dart';
import 'pengguna.dart';

final repoAuthProvider = Provider<RepoAuth>((ref) => RepoAuth(ref));

/// Client ID web dari Google Cloud (dipakai server memeriksa ID token). Diisi saat build:
/// --dart-define=GOOGLE_SERVER_CLIENT_ID=xxx.apps.googleusercontent.com
const _idKlienGoogle = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

/// Tiket dari Lanjutkan dengan Google untuk akun baru. Ikut terkirim saat kode OTP diverifikasi
/// supaya akun Google tersambung ke nomor HP itu (ALUR 2.2, C012).
final tiketGoogleProvider = NotifierProvider<TiketGoogle, GooglePerluNomor?>(TiketGoogle.new);

class TiketGoogle extends Notifier<GooglePerluNomor?> {
  @override
  GooglePerluNomor? build() => null;
  void pasang(GooglePerluNomor? google) => state = google;
}

/// Hasil Lanjutkan dengan Google: langsung masuk, atau akun baru yang masih perlu nomor HP.
sealed class HasilGoogle {}

class GoogleMasuk extends HasilGoogle {
  GoogleMasuk(this.pengguna, this.baru);
  final Pengguna pengguna;
  final bool baru;
}

class GooglePerluNomor extends HasilGoogle {
  GooglePerluNomor({required this.tiket, this.nama, this.email});
  final String tiket;
  final String? nama;
  final String? email;
}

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
    final tiket = _ref.read(tiketGoogleProvider)?.tiket;
    final d = await minta(
      () async => _ref
          .read(apiProvider)
          .post('/auth/verify', data: {'phone': nomor, 'code': kode, 'device_name': await _namaPerangkat(), 'google_ticket': ?tiket}),
    );
    _ref.read(tiketGoogleProvider.notifier).pasang(null);
    return _simpanSesi(d);
  }

  Future<({Pengguna pengguna, bool baru})> _simpanSesi(Map<String, dynamic> d) async {
    await _ref.read(penyimpananProvider).simpanToken(d['token'] as String);
    return (pengguna: Pengguna.dariJson(Map<String, dynamic>.from(d['user'] as Map)), baru: d['is_new'] as bool);
  }

  static bool _googleSiap = false;

  /// Pemilih akun Google bawaan Android, lalu ID token dikirim ke server. Null kalau pengguna membatalkan.
  Future<HasilGoogle?> masukGoogle() async {
    if (_idKlienGoogle.isEmpty) {
      throw const GalatApi('google_belum_disiapkan', 'Masuk dengan Google belum disiapkan. Pakai nomor HP dulu.');
    }
    final google = GoogleSignIn.instance;
    if (!_googleSiap) {
      await google.initialize(serverClientId: _idKlienGoogle);
      _googleSiap = true;
    }
    final GoogleSignInAccount akun;
    try {
      akun = await google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw const GalatApi('google_gagal', 'Masuk dengan Google gagal. Coba lagi atau pakai nomor HP.');
    }
    final idToken = akun.authentication.idToken;
    if (idToken == null) throw const GalatApi('google_gagal', 'Masuk dengan Google gagal. Coba lagi atau pakai nomor HP.');

    final d = await minta(
      () async => _ref.read(apiProvider).post('/auth/google', data: {'id_token': idToken, 'device_name': await _namaPerangkat()}),
    );
    if (d['needs_phone'] == true) {
      return GooglePerluNomor(tiket: d['google_ticket'] as String, nama: d['name'] as String?, email: d['email'] as String?);
    }
    final s = await _simpanSesi(d);
    return GoogleMasuk(s.pengguna, s.baru);
  }

  Future<Pengguna> saya() async => Pengguna.dariJson(await minta(() => _ref.read(apiProvider).get('/me')));

  Future<Pengguna> lengkapiProfil(String nama, String email) async =>
      Pengguna.dariJson(await minta(() => _ref.read(apiProvider).put('/me', data: {'name': nama, 'email': email})));

  Future<void> keluar() async {
    if (_googleSiap) await GoogleSignIn.instance.signOut();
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
