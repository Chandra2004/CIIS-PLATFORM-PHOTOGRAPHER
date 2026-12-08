import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/galat.dart';
import '../../core/penyimpanan.dart';
import 'pengguna.dart';
import 'repo_auth.dart';

enum StatusSesi { memuat, tamu, masuk, gagalMuat }

class Sesi {
  const Sesi(this.status, {this.pengguna, this.galat});
  final StatusSesi status;
  final Pengguna? pengguna;
  final GalatApi? galat;

  bool get perluLengkapiProfil => status == StatusSesi.masuk && !(pengguna?.profilLengkap ?? false);
}

/// Status masuk untuk seluruh aplikasi. Token tersimpan = tetap masuk 90 hari tanpa OTP (ALUR 2.3).
final sesiProvider = NotifierProvider<SesiNotifier, Sesi>(SesiNotifier.new);

class SesiNotifier extends Notifier<Sesi> {
  @override
  Sesi build() {
    Future.microtask(muat);
    return const Sesi(StatusSesi.memuat);
  }

  Future<void> muat() async {
    state = const Sesi(StatusSesi.memuat);
    final token = await ref.read(penyimpananProvider).token();
    if (token == null) {
      state = const Sesi(StatusSesi.tamu);
      return;
    }
    try {
      state = Sesi(StatusSesi.masuk, pengguna: await ref.read(repoAuthProvider).saya());
    } on GalatApi catch (g) {
      if (g.kode == 'perlu_masuk') {
        await ref.read(penyimpananProvider).hapusToken();
        state = const Sesi(StatusSesi.tamu);
      } else {
        state = Sesi(StatusSesi.gagalMuat, galat: g);
      }
    }
  }

  void masuk(Pengguna p) => state = Sesi(StatusSesi.masuk, pengguna: p);

  Future<void> keluar() async {
    try {
      await ref.read(repoAuthProvider).keluar();
    } on GalatApi {
      // Token lokal tetap dihapus walaupun server tidak terjangkau.
    }
    state = const Sesi(StatusSesi.tamu);
  }
}

/// Halaman yang dibuka sebelum tamu diminta masuk (misalnya profil fotografer). Setelah berhasil masuk,
/// pengguna dikembalikan ke halaman ini (lihat kembaliSetelahMasuk di layar_otp.dart).
String? ruteSebelumMasuk;
