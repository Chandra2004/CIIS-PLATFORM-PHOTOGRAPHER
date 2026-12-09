import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api.dart';

class JenisFoto {
  const JenisFoto(this.id, this.kategoriId, this.nama, {this.butuhFlash = false, this.butuhCadangan = false});
  final int id;
  final int kategoriId;
  final String nama;
  final bool butuhFlash;
  final bool butuhCadangan;
}

class Kategori {
  const Kategori(this.id, this.nama, this.jenis, {this.ikon});
  final int id;
  final String nama;
  final List<JenisFoto> jenis;

  /// Nama ikon Phosphor, misalnya graduation-cap.
  final String? ikon;
}

class Kecamatan {
  const Kecamatan(this.id, this.nama);
  final int id;
  final String nama;
}

class Kota {
  const Kota(this.id, this.nama, this.aktif, this.kecamatan);
  final int id;
  final String nama;
  final bool aktif;
  final List<Kecamatan> kecamatan;
}

class Katalog {
  const Katalog(this.kategori, this.kota);
  final List<Kategori> kategori;
  final List<Kota> kota;

  JenisFoto? jenis(int id) => kategori.expand((k) => k.jenis).where((j) => j.id == id).firstOrNull;
}

/// Kategori, jenis foto, kota, dan kecamatan dari GET /catalog.
final katalogProvider = FutureProvider<Katalog>((ref) async {
  final d = await minta(() => ref.read(apiProvider).get('/catalog'));
  return Katalog(
    [
      for (final k in d['categories'] as List)
        Kategori(k['id'] as int, k['name'] as String, ikon: k['icon'] as String?, [
          for (final j in k['photo_types'] as List)
            JenisFoto(
              j['id'] as int,
              k['id'] as int,
              j['name'] as String,
              butuhFlash: j['requires_flash'] == true || j['requires_flash'] == 1,
              butuhCadangan: j['requires_backup'] == true || j['requires_backup'] == 1,
            ),
        ]),
    ],
    [
      for (final c in d['cities'] as List)
        Kota(c['id'] as int, c['name'] as String, c['status'] == 'aktif', [
          for (final k in c['districts'] as List) Kecamatan(k['id'] as int, k['name'] as String),
        ]),
    ],
  );
});
