import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/galat.dart';
import '../features/auth/layar_daftar.dart';
import '../features/auth/layar_google.dart';
import '../features/auth/layar_lengkapi_profil.dart';
import '../features/auth/layar_otp.dart';
import '../features/auth/layar_tunggu.dart';
import '../features/auth/repo_auth.dart';
import '../features/auth/sesi.dart';
import '../features/cari/layar_bandingkan.dart';
import '../features/cari/layar_beranda.dart';
import '../features/kenal/layar_pengenalan.dart';
import '../features/cari/layar_cari.dart';
import '../features/cari/layar_hasil.dart';
import '../features/cari/layar_peta_hasil.dart';
import '../features/cari/layar_profil_fotografer.dart';
import '../features/cari/model_cari.dart';
import '../features/mitra/layar_balasan_otomatis.dart';
import '../features/mitra/layar_mitra.dart';
import '../features/mitra/layar_siap.dart';
import '../features/pesan/layar_bayar.dart';
import '../features/pesan/layar_isi_pesanan.dart';
import '../features/pesan/model_pesan.dart';
import '../features/pengajuan/layar_pengajuan.dart';
import 'aplikasi.dart';
import 'flavor.dart';

/// Rute aplikasi. Arah otomatis mengikuti status sesi:
/// belum masuk ke /masuk (Ciis boleh /beranda sebagai tamu), akun baru ke /lengkapi-profil, sisanya ke /beranda.
final routerProvider = Provider<GoRouter>((ref) {
  final segarkan = ValueNotifier<int>(0);
  ref.listen(sesiProvider, (_, _) => segarkan.value++);
  ref.listen(pengenalanProvider, (_, _) => segarkan.value++);
  ref.onDispose(segarkan.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: segarkan,
    redirect: (context, state) {
      final sesi = ref.read(sesiProvider);
      final lokasi = state.matchedLocation;
      final diMasuk = lokasi.startsWith('/masuk');
      final mitra = KonfigurasiFlavor.aktif.flavor == Flavor.mitra;

      switch (sesi.status) {
        case StatusSesi.memuat:
        case StatusSesi.gagalMuat:
          return lokasi == '/' ? null : '/';
        case StatusSesi.tamu:
          // Ciis Mitra tanpa layar pengenalan: langsung Masuk (keputusan 6 Des 2026).
          if (mitra) return diMasuk ? null : '/masuk';
          // Ciis: layar pengenalan sekali per HP sebelum yang lain (ALUR 2.1 langkah 2).
          final kenal = ref.read(pengenalanProvider);
          if (kenal == null) return lokasi == '/' ? null : '/';
          if (!kenal) return lokasi == '/pengenalan' ? null : '/pengenalan';
          if (lokasi == '/pengenalan') return '/beranda';
          if (diMasuk) return null;
          // Ciis boleh dipakai melihat-lihat tanpa akun (ALUR 2.1 langkah 3 dan 3.1).
          return _rutePublik(lokasi) ? null : '/beranda';
        case StatusSesi.masuk:
          if (sesi.perluLengkapiProfil) return lokasi == '/lengkapi-profil' ? null : '/lengkapi-profil';
          if (mitra) {
            // Ciis Mitra: formulir pengajuan sampai disetujui admin (ALUR 2.2 langkah 3 dan 4.1).
            final status = sesi.pengguna?.statusPengajuan;
            if (status == null || status == 'draf') return lokasi == '/pengajuan/isi' ? null : '/pengajuan/isi';
            if (status == 'perlu_perbaikan') return lokasi.startsWith('/pengajuan') ? null : '/pengajuan';
            if (status == 'menunggu' || status == 'verifikasi_ulang') return lokasi == '/pengajuan' ? null : '/pengajuan';
          }
          if (!mitra && (_rutePublik(lokasi) || lokasi == '/favorit' || lokasi.startsWith('/pesan'))) return null;
          if (mitra && lokasi.startsWith('/mitra/')) return null;
          // Ciis: layar OTP sendiri yang menutup halaman Masuk dan kembali ke halaman sebelumnya (kembaliSetelahMasuk).
          if (!mitra && diMasuk) return null;
          if (lokasi == '/pengenalan') return '/beranda';
          return lokasi == '/beranda' ? null : '/beranda';
      }
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const LayarSplash()),
      GoRoute(path: '/pengenalan', builder: (_, _) => const LayarPengenalan()),
      GoRoute(path: '/bandingkan/pilih', builder: (_, _) => const LayarPilihBandingkan()),
      GoRoute(
        path: '/bandingkan',
        builder: (_, s) => LayarBandingkan(ids: s.uri.queryParameters['ids'] ?? ''),
      ),
      GoRoute(path: '/masuk', builder: (_, _) => const LayarDaftar()),
      GoRoute(
        path: '/masuk/kode',
        builder: (_, s) {
          // Saat router menyusun ulang tumpukan (misalnya setelah berhasil masuk), extra bisa kosong.
          final x = s.extra;
          return x is ({String nomor, InfoKode? info}) ? LayarOtp(nomor: x.nomor, info: x.info) : const LayarDaftar();
        },
      ),
      GoRoute(
        path: '/masuk/google',
        builder: (_, s) => s.extra is GooglePerluNomor ? LayarLengkapiNomorGoogle(google: s.extra! as GooglePerluNomor) : const LayarDaftar(),
      ),
      GoRoute(path: '/masuk/google-terpakai', builder: (_, s) => LayarGoogleTerpakai(email: s.extra as String?)),
      GoRoute(
        path: '/masuk/tunggu',
        builder: (_, s) => s.extra is GalatApi ? LayarTunggu(galat: s.extra! as GalatApi) : const LayarDaftar(),
      ),
      GoRoute(path: '/lengkapi-profil', builder: (_, _) => const LayarLengkapiProfil()),
      GoRoute(path: '/pengajuan', builder: (_, _) => const LayarStatusPengajuan()),
      GoRoute(
        path: '/pengajuan/isi',
        builder: (_, s) => LayarPengajuan(
          mulai: int.tryParse(s.uri.queryParameters['langkah'] ?? '') ?? 0,
          perbaiki: s.uri.queryParameters['perbaiki'] == '1',
        ),
      ),
      GoRoute(
        path: '/beranda',
        builder: (_, _) => KonfigurasiFlavor.aktif.flavor == Flavor.mitra ? const LayarUtamaMitra() : const LayarUtamaCiis(),
      ),
      // Pesan dan bayar (ALUR 3.6 dan 3.7).
      GoRoute(
        path: '/pesan/isi/:slug',
        builder: (_, s) =>
            LayarIsiPesanan(
              slug: s.pathParameters['slug']!,
              tanggal: DateTime.tryParse(s.uri.queryParameters['tanggal'] ?? ''),
              idPaket: int.tryParse(s.uri.queryParameters['paket'] ?? ''),
            ),
      ),
      GoRoute(
        path: '/pesan/ringkasan',
        builder: (_, s) {
          final x = s.extra;
          return x is ({IsianPesanan isian, ProfilFotografer profil, String jenis})
              ? LayarRingkasan(isian: x.isian, profil: x.profil, jenis: x.jenis)
              : const LayarUtamaCiis();
        },
      ),
      GoRoute(
        path: '/pesan/halangan',
        builder: (_, s) {
          final x = s.extra;
          return x is ({GalatApi galat, IsianPesanan isian, ProfilFotografer profil})
              ? LayarHalangan(galat: x.galat, isian: x.isian, profil: x.profil)
              : const LayarUtamaCiis();
        },
      ),
      GoRoute(
        path: '/pesan/status/:kode',
        builder: (_, s) => LayarStatusBayar(kode: s.pathParameters['kode']!),
      ),
      GoRoute(
        path: '/pesanan/:kode',
        builder: (_, s) => LayarDetailPesanan(kode: s.pathParameters['kode']!),
      ),
      // Ciis Mitra: pesanan masuk layar penuh dan detail pesanan (ALUR 4.5).
      GoRoute(
        path: '/mitra/masuk/:kode',
        builder: (_, s) => LayarPesananMasuk(kode: s.pathParameters['kode']!),
      ),
      GoRoute(
        path: '/mitra/pesanan/:kode',
        builder: (_, s) => LayarPesananMitra(kode: s.pathParameters['kode']!),
      ),
      GoRoute(path: '/mitra/paket', builder: (_, _) => const LayarPaketMitra()),
      GoRoute(path: '/mitra/rekening', builder: (_, _) => const LayarRekening()),
      GoRoute(path: '/mitra/balasan-otomatis', builder: (_, _) => const LayarBalasanOtomatis()),
      GoRoute(path: '/cari', builder: (_, _) => const LayarCari()),
      GoRoute(path: '/hasil', builder: (_, _) => const LayarHasil()),
      GoRoute(path: '/hasil/peta', builder: (_, _) => const LayarPetaHasil()),
      GoRoute(path: '/favorit', builder: (_, _) => const LayarFavorit()),
      GoRoute(
        path: '/fotografer/:slug',
        builder: (_, s) => LayarProfilFotografer(slug: s.pathParameters['slug']!),
        routes: [
          GoRoute(path: 'foto', builder: (_, s) => LayarSemuaFoto(slug: s.pathParameters['slug']!)),
          GoRoute(
            path: 'album/:id',
            builder: (_, s) => LayarAlbum(slug: s.pathParameters['slug']!, albumId: int.parse(s.pathParameters['id']!)),
          ),
        ],
      ),
      GoRoute(
        path: '/foto',
        builder: (_, s) {
          final x = s.extra;
          return x is ({List<String> foto, int mulai}) ? LayarFotoPenuh(foto: x.foto, mulai: x.mulai) : const LayarFotoPenuh(foto: []);
        },
      ),
    ],
  );
});

/// Halaman Ciis yang boleh dibuka tamu: beranda, cari, hasil, profil fotografer, album, dan foto.
bool _rutePublik(String lokasi) =>
    lokasi == '/beranda' ||
    lokasi == '/cari' ||
    lokasi == '/hasil' ||
    lokasi == '/hasil/peta' ||
    lokasi == '/foto' ||
    lokasi.startsWith('/bandingkan') ||
    lokasi.startsWith('/fotografer/');
