import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../auth/sesi.dart';
import '../pengajuan/katalog.dart';
import 'model_cari.dart';

final repoCariProvider = Provider<RepoCari>((ref) => RepoCari(ref));

/// Pemanggil API beranda, pencarian, profil, favorit, dan riwayat (API.md bagian 2 dan 3).
class RepoCari {
  RepoCari(this._ref);
  final Ref _ref;

  Dio get _api => _ref.read(apiProvider);

  Future<Beranda> beranda({int? kotaId}) async {
    final d = await minta(() => _api.get('/home', queryParameters: {'city_id': ?kotaId}));
    final p = d['announcement'] as Map?;
    return Beranda(
      populer: [for (final k in d['popular'] as List) KartuFotografer.dariJson(Map<String, dynamic>.from(k as Map))],
      terakhirDilihat: [for (final k in d['recently_viewed'] as List) KartuFotografer.dariJson(Map<String, dynamic>.from(k as Map))],
      pencarianPopuler: [for (final s in d['popular_searches'] as List) '$s'],
      pengumuman: p == null ? null : (judul: p['title'] as String, isi: p['body'] as String),
      kosongAkhirPekan: [for (final k in (d['weekend_free'] as List? ?? const [])) KartuFotografer.dariJson(Map<String, dynamic>.from(k as Map))],
      populerBerikutnya: d['popular_next_page'] as int?,
      banner: [for (final b in (d['banners'] as List? ?? const [])) BannerBeranda.dariJson(Map<String, dynamic>.from(b as Map))],
      untukmu: switch (d['for_you']) {
        final Map u => (
          label: u['label'] as String,
          kategoriId: u['category_id'] as int,
          kotaId: u['city_id'] as int,
          kartu: [for (final k in u['photographers'] as List) KartuFotografer.dariJson(Map<String, dynamic>.from(k as Map))],
        ),
        _ => null,
      },
    );
  }

  /// Lanjutan grid Fotografer populer saat Beranda digulir.
  Future<({List<KartuFotografer> kartu, int? berikutnya})> populer(int halaman) async {
    final d = await mintaUtuh(() => _api.get('/home/popular', queryParameters: {'page': halaman}));
    return (
      kartu: [for (final k in d['data'] as List) KartuFotografer.dariJson(Map<String, dynamic>.from(k as Map))],
      berikutnya: (d['meta'] as Map)['next_page'] as int?,
    );
  }

  Future<({List<Saran> saran, String? mungkin})> saran(String kata) async {
    final d = await mintaUtuh(() => _api.get('/search/suggest', queryParameters: {'q': kata}));
    return (
      saran: [
        for (final s in d['data'] as List)
          Saran(s['type'] as String, s['id'] as int, s['label'] as String, s['subtitle'] as String?, slug: s['slug'] as String?),
      ],
      mungkin: d['did_you_mean'] as String?,
    );
  }

  Future<HasilCari> cari(FilterCari f, {int halaman = 1}) async {
    final d = await mintaUtuh(() => _api.get('/photographers', queryParameters: f.keQuery(halaman: halaman)));
    return HasilCari.dariJson(d);
  }

  Future<void> kabari(FilterCari f) => minta(
    () => _api.post('/availability-alerts', data: {'category_id': f.kategoriId, 'city_id': f.kotaId, 'date': tanggalApi(f.tanggal!)}),
  );

  Future<ProfilFotografer> profil(String slug) async => ProfilFotografer.dariJson(await minta(() => _api.get('/photographers/$slug')));

  Future<Map<DateTime, StatusTanggal>> ketersediaan(String slug, DateTime bulan) async {
    final d = await mintaUtuh(
      () => _api.get('/photographers/$slug/availability', queryParameters: {'month': tanggalApi(bulan).substring(0, 7)}),
    );
    return {for (final h in d['data'] as List) DateTime.parse(h['date'] as String): statusTanggalDari(h['status'] as String)};
  }

  Future<List<Ulasan>> ulasan(String slug, {int? bintang, bool denganFoto = false}) async {
    final d = await mintaUtuh(
      () => _api.get('/photographers/$slug/reviews', queryParameters: {'rating': ?bintang, if (denganFoto) 'with_photos': 1}),
    );
    return [for (final u in d['data'] as List) Ulasan.dariJson(Map<String, dynamic>.from(u as Map))];
  }

  Future<void> ubahFavorit(int id, bool simpan) async {
    if (simpan) {
      await mintaUtuh(() => _api.post('/me/favorites', data: {'photographer_id': id}));
    } else {
      await mintaUtuh(() => _api.delete('/me/favorites/$id'));
    }
  }

  Future<List<KartuFotografer>> daftarFavorit() async {
    final d = await mintaUtuh(() => _api.get('/me/favorites'));
    return [for (final k in d['data'] as List) KartuFotografer.dariJson(Map<String, dynamic>.from(k as Map))];
  }

  Future<List<RiwayatCari>> riwayat() async {
    final d = await mintaUtuh(() => _api.get('/me/search-history'));
    return [
      for (final r in d['data'] as List)
        RiwayatCari(
          r['id'] as int,
          r['query'] as String?,
          r['city_id'] as int?,
          r['city'] as String?,
          r['event_date'] == null ? null : DateTime.parse(r['event_date'] as String),
          r['category_id'] as int?,
        ),
    ];
  }

  Future<void> hapusRiwayat([int? id]) => mintaUtuh(() => _api.delete(id == null ? '/me/search-history' : '/me/search-history/$id'));
}

/// Data beranda. Dimuat ulang saat status masuk berubah (tamu dan akun melihat isi berbeda).
final berandaProvider = FutureProvider<Beranda>((ref) {
  ref.watch(sesiProvider.select((s) => s.status));
  // Banner per kota: kota pencarian terakhir, kalau belum ada kota bawaan. Dimuat ulang hanya saat kotanya berubah.
  final kotaTerakhir = ref.watch(riwayatCariProvider.select((r) => r.value?.where((x) => x.kotaId != null).firstOrNull?.kotaId));
  final kotaBawaan = ref.watch(filterCariProvider.select((f) => f.kotaId));
  return ref.read(repoCariProvider).beranda(kotaId: kotaTerakhir ?? kotaBawaan);
});

/// Pencarian terakhir (hanya untuk akun yang sudah masuk).
final riwayatCariProvider = FutureProvider<List<RiwayatCari>>((ref) {
  final masuk = ref.watch(sesiProvider.select((s) => s.status == StatusSesi.masuk));
  return masuk ? ref.read(repoCariProvider).riwayat() : Future.value(const []);
});

/// Isian pencarian yang sedang dipakai, dibagi halaman Cari dan Hasil.
final filterCariProvider = NotifierProvider<FilterCariNotifier, FilterCari>(FilterCariNotifier.new);

class FilterCariNotifier extends Notifier<FilterCari> {
  @override
  FilterCari build() {
    // Kota bawaan: kota pertama yang sudah dibuka (Surabaya).
    final katalog = ref.watch(katalogProvider).value;
    final kota = katalog?.kota.where((k) => k.aktif).firstOrNull;
    return FilterCari(kotaId: kota?.id, kotaNama: kota?.nama);
  }

  void ganti(FilterCari f) => state = f;
}

// Hasil dan profil bergantung pada akun (hati favorit, terakhir dilihat), jadi dimuat ulang saat status masuk berubah.
final hasilCariProvider = FutureProvider.autoDispose.family<HasilCari, FilterCari>((ref, f) async {
  final masuk = ref.watch(sesiProvider.select((s) => s.status)) == StatusSesi.masuk;
  final hasil = await ref.read(repoCariProvider).cari(f);
  // Server mencatat pencarian ini di Pencarian terakhir.
  if (masuk) ref.invalidate(riwayatCariProvider);
  return hasil;
});

final profilProvider = FutureProvider.autoDispose.family<ProfilFotografer, String>((ref, slug) async {
  final masuk = ref.watch(sesiProvider.select((s) => s.status)) == StatusSesi.masuk;
  final p = await ref.read(repoCariProvider).profil(slug);
  // Server mencatat profil ini di Terakhir dilihat; segarkan beranda supaya langsung tampil.
  if (masuk) ref.invalidate(berandaProvider);
  return p;
});

final ulasanProvider = FutureProvider.autoDispose.family<List<Ulasan>, ({String slug, int? bintang, bool denganFoto})>(
  (ref, k) => ref.read(repoCariProvider).ulasan(k.slug, bintang: k.bintang, denganFoto: k.denganFoto),
);

/// Fotografer yang favoritnya diubah di HP ini, supaya hati di semua kartu langsung ikut berubah.
final favoritLokalProvider = NotifierProvider<FavoritLokal, Map<int, bool>>(FavoritLokal.new);

class FavoritLokal extends Notifier<Map<int, bool>> {
  @override
  Map<int, bool> build() {
    ref.watch(sesiProvider.select((s) => s.status));
    return {};
  }

  bool nilai(KartuFotografer k) => state[k.id] ?? k.favorit;

  Future<void> ubah(KartuFotografer k) async {
    final baru = !nilai(k);
    state = {...state, k.id: baru};
    try {
      await ref.read(repoCariProvider).ubahFavorit(k.id, baru);
    } catch (_) {
      state = {...state, k.id: !baru};
      rethrow;
    }
  }
}
