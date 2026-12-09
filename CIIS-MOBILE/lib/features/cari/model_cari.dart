/// Data pencarian dan profil fotografer dari API.md bagian 3.
library;

T? _opsi<T>(Object? v) => v is T ? v : null;
int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
double _desimal(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

/// Kartu fotografer di beranda, hasil pencarian, dan favorit.
class KartuFotografer {
  const KartuFotografer({
    required this.id,
    required this.slug,
    required this.nama,
    required this.namaPendek,
    this.sampul,
    required this.rating,
    required this.jumlahUlasan,
    required this.berpengalaman,
    required this.instan,
    required this.pro,
    required this.favorit,
    this.jarakKm,
    required this.harga,
    this.hargaMulai = false,
    this.kategori,
    this.jamKosong = const [],
    this.tanggalKosong = const [],
    this.kosongPada,
    this.jumlahJamKosong = 0,
    this.lat,
    this.lng,
  });

  factory KartuFotografer.dariJson(Map<String, dynamic> j) => KartuFotografer(
    id: _int(j['id']),
    slug: j['slug'] as String,
    nama: j['name'] as String,
    namaPendek: (j['short_name'] ?? j['name']) as String,
    sampul: _opsi<String>(j['cover_url']),
    rating: _desimal(j['rating_avg']),
    jumlahUlasan: _int(j['rating_count']),
    berpengalaman: j['is_experienced'] == true,
    instan: j['is_instant'] == true,
    pro: j['is_pro'] == true,
    favorit: j['is_favorite'] == true,
    jarakKm: j['distance_km'] == null ? null : _int(j['distance_km']),
    harga: _int(j['price']),
    hargaMulai: j['price_is_from'] == true,
    kategori: _opsi<String>(j['category']),
    jamKosong: [for (final t in (j['free_times'] as List? ?? const [])) '$t'],
    tanggalKosong: [for (final t in (j['free_dates'] as List? ?? const [])) DateTime.parse('$t')],
    kosongPada: j['free_date'] == null ? null : DateTime.parse(j['free_date'] as String),
    jumlahJamKosong: j['free_hours'] == null ? 0 : _int(j['free_hours']),
    lat: j['lat'] == null ? null : _desimal(j['lat']),
    lng: j['lng'] == null ? null : _desimal(j['lng']),
  );

  final int id;
  final String slug;
  final String nama;
  final String namaPendek;
  final String? sampul;
  final double rating;
  final int jumlahUlasan;
  final bool berpengalaman;
  final bool instan;
  final bool pro;
  final bool favorit;
  final int? jarakKm;
  /// Harga paket termurah di kategori yang dicari (RULES 2).
  final int harga;

  /// Lebih dari satu paket: ditulis "mulai".
  final bool hargaMulai;
  final String? kategori;
  final List<String> jamKosong;

  /// Pencarian tanpa tanggal: tanggal yang masih kosong dalam 30 hari ke depan.
  final List<DateTime> tanggalKosong;

  /// Beranda "Masih kosong akhir pekan ini": hari dan jumlah jam kosongnya.
  final DateTime? kosongPada;
  final int jumlahJamKosong;

  /// Titik pin di Peta: area dasar fotografer, dibulatkan sekitar 1 km.
  final double? lat;
  final double? lng;

  /// "Prewedding · mulai" atau "Prewedding"; kata "mulai" hanya kalau paketnya lebih dari satu (RULES 2).
  /// Nama kategori dipendekkan ke kata pertama, seperti desain: "Prewedding & Pernikahan" jadi "Prewedding".
  /// Kategori di atas harga ("Prewedding"). Tanpa kata "mulai" (diputuskan user 8 Des): harga = paket termurah.
  String get labelHarga => kategori?.split(' & ').first ?? 'Paket';

  KartuFotografer denganFavorit(bool f) => KartuFotografer(
    id: id,
    slug: slug,
    nama: nama,
    namaPendek: namaPendek,
    sampul: sampul,
    rating: rating,
    jumlahUlasan: jumlahUlasan,
    berpengalaman: berpengalaman,
    instan: instan,
    pro: pro,
    favorit: f,
    jarakKm: jarakKm,
    harga: harga,
    hargaMulai: hargaMulai,
    kategori: kategori,
    jamKosong: jamKosong,
    tanggalKosong: tanggalKosong,
    kosongPada: kosongPada,
    jumlahJamKosong: jumlahJamKosong,
    lat: lat,
    lng: lng,
  );
}

enum Urutan {
  cocok('Paling cocok', 'Rating, jarak, dan jadwal'),
  terdekat('Terdekat', null),
  rating('Rating tertinggi', null),
  termurah('Harga terendah', null),
  termahal('Harga tertinggi', null);

  const Urutan(this.label, this.keterangan);
  final String label;
  final String? keterangan;
}

/// Isian pencarian yang dibagi halaman Cari dan Hasil pencarian.
class FilterCari {
  const FilterCari({
    this.kotaId,
    this.kotaNama,
    this.tanggal,
    this.kategoriId,
    this.jenisFotoId,
    this.kata,
    this.persis = false,
    this.urutan = Urutan.cocok,
    this.hargaMin,
    this.hargaMaks,
    this.ratingMin,
    this.hanyaInstan = false,
    this.lat,
    this.lng,
  });

  final int? kotaId;
  final String? kotaNama;
  final DateTime? tanggal;
  final int? kategoriId;
  final int? jenisFotoId;
  final String? kata;

  /// Cari kata apa adanya, tanpa dibetulkan (tautan "Cari ... saja").
  final bool persis;
  final Urutan urutan;
  final int? hargaMin;
  final int? hargaMaks;
  final double? ratingMin;
  final bool hanyaInstan;

  /// Lokasi HP untuk urutan Terdekat (ALUR 3.5: izin lokasi opsional).
  final double? lat;
  final double? lng;

  /// Tanggal boleh kosong: berarti tanggal fleksibel (Kapan saja), dipilih saat memesan.
  bool get lengkap => kotaId != null;

  /// Jumlah filter di lembar Filter yang sedang aktif.
  int get jumlahFilter => (hargaMin != null || hargaMaks != null ? 1 : 0) + (ratingMin != null ? 1 : 0) + (hanyaInstan ? 1 : 0);

  FilterCari salin({
    int? kotaId,
    String? kotaNama,
    DateTime? tanggal,
    int? Function()? kategoriId,
    int? Function()? jenisFotoId,
    String? Function()? kata,
    bool? persis,
    Urutan? urutan,
    int? Function()? hargaMin,
    int? Function()? hargaMaks,
    double? Function()? ratingMin,
    bool? hanyaInstan,
    ({double lat, double lng})? titik,
    bool fleksibel = false,
  }) => FilterCari(
    kotaId: kotaId ?? this.kotaId,
    kotaNama: kotaNama ?? this.kotaNama,
    tanggal: fleksibel ? null : (tanggal ?? this.tanggal),
    kategoriId: kategoriId != null ? kategoriId() : this.kategoriId,
    jenisFotoId: jenisFotoId != null ? jenisFotoId() : this.jenisFotoId,
    kata: kata != null ? kata() : this.kata,
    persis: persis ?? this.persis,
    urutan: urutan ?? this.urutan,
    hargaMin: hargaMin != null ? hargaMin() : this.hargaMin,
    hargaMaks: hargaMaks != null ? hargaMaks() : this.hargaMaks,
    ratingMin: ratingMin != null ? ratingMin() : this.ratingMin,
    hanyaInstan: hanyaInstan ?? this.hanyaInstan,
    lat: titik?.lat ?? lat,
    lng: titik?.lng ?? lng,
  );

  /// Filter di lembar Filter dikosongkan (tombol Reset).
  FilterCari tanpaFilter() => salin(hargaMin: () => null, hargaMaks: () => null, ratingMin: () => null, hanyaInstan: false);

  Map<String, dynamic> keQuery({int halaman = 1}) => {
    'city_id': kotaId,
    if (tanggal != null) 'date': _tgl(tanggal!),
    if (jenisFotoId != null) 'photo_type_id': jenisFotoId,
    if (jenisFotoId == null && kategoriId != null) 'category_id': kategoriId,
    if ((kata ?? '').trim().isNotEmpty) 'q': kata!.trim(),
    if (persis) 'exact': 1,
    'sort': urutan.name,
    'min_price': ?hargaMin,
    'max_price': ?hargaMaks,
    'min_rating': ?ratingMin,
    if (hanyaInstan) 'instant_only': 1,
    'lat': ?lat,
    'lng': ?lng,
    'page': halaman,
  };

  @override
  bool operator ==(Object other) =>
      other is FilterCari &&
      other.kotaId == kotaId &&
      other.tanggal == tanggal &&
      other.kategoriId == kategoriId &&
      other.jenisFotoId == jenisFotoId &&
      other.kata == kata &&
      other.persis == persis &&
      other.urutan == urutan &&
      other.hargaMin == hargaMin &&
      other.hargaMaks == hargaMaks &&
      other.ratingMin == ratingMin &&
      other.hanyaInstan == hanyaInstan &&
      other.lat == lat &&
      other.lng == lng;

  @override
  int get hashCode =>
      Object.hash(kotaId, tanggal, kategoriId, jenisFotoId, kata, persis, urutan, hargaMin, hargaMaks, ratingMin, hanyaInstan, lat, lng);
}

String _tgl(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

class HasilCari {
  const HasilCari({
    required this.kartu,
    required this.disorot,
    required this.total,
    required this.judul,
    this.halamanTerakhir = 1,
    this.hargaTermurah,
    this.hargaTermahal,
    this.dibetulkanDari,
    this.dibetulkanJadi,
  });

  factory HasilCari.dariJson(Map<String, dynamic> j) {
    final meta = Map<String, dynamic>.from(j['meta'] as Map);
    final rentang = Map<String, dynamic>.from(meta['price_range'] as Map? ?? const {});
    return HasilCari(
      kartu: [for (final k in j['data'] as List) KartuFotografer.dariJson(Map<String, dynamic>.from(k as Map))],
      disorot: [for (final k in (j['featured'] as List? ?? const [])) KartuFotografer.dariJson(Map<String, dynamic>.from(k as Map))],
      total: _int(meta['total']),
      halamanTerakhir: meta['last_page'] == null ? 1 : _int(meta['last_page']),
      judul: meta['title'] as String? ?? 'Hasil pencarian',
      hargaTermurah: rentang['min'] == null ? null : _int(rentang['min']),
      hargaTermahal: rentang['max'] == null ? null : _int(rentang['max']),
      dibetulkanDari: _opsi<String>(meta['corrected_from']),
      dibetulkanJadi: _opsi<String>(meta['corrected_to']),
    );
  }

  final List<KartuFotografer> kartu;
  final List<KartuFotografer> disorot;
  final int total;
  final String judul;

  /// Server mengirim 20 fotografer per halaman; halaman berikutnya dimuat saat daftar digulir ke bawah.
  final int halamanTerakhir;
  final int? hargaTermurah;
  final int? hargaTermahal;
  final String? dibetulkanDari;
  final String? dibetulkanJadi;
}

class Saran {
  const Saran(this.jenis, this.id, this.label, this.keterangan, {this.slug});
  final String jenis; // kategori, jenis_foto, kota, fotografer
  final int id;
  final String label;
  final String? keterangan;
  final String? slug;
}

class RiwayatCari {
  const RiwayatCari(this.id, this.kata, this.kotaId, this.kota, this.tanggal, this.kategoriId);
  final int id;
  final String? kata;
  final int? kotaId;
  final String? kota;
  final DateTime? tanggal;
  final int? kategoriId;
}

class Beranda {
  const Beranda({
    required this.populer,
    required this.terakhirDilihat,
    required this.pencarianPopuler,
    this.pengumuman,
    this.kosongAkhirPekan = const [],
    this.populerBerikutnya,
    this.banner = const [],
    this.untukmu,
  });
  final List<KartuFotografer> populer;

  /// Banner dari admin (tabel home_banners), urut sesuai `sort`.
  final List<BannerBeranda> banner;

  /// Sesuai pencarianmu: kategori dan kota pencarian terakhir; null untuk tamu atau tanpa riwayat.
  final ({String label, int kategoriId, int kotaId, List<KartuFotografer> kartu})? untukmu;
  final List<KartuFotografer> kosongAkhirPekan;

  /// Halaman berikutnya grid Fotografer populer; null kalau sudah habis.
  final int? populerBerikutnya;
  final List<KartuFotografer> terakhirDilihat;
  final List<String> pencarianPopuler;
  final ({String judul, String isi})? pengumuman;
}

class Album {
  const Album({required this.id, required this.judul, this.kategori, this.lokasi, this.bulan, required this.foto, this.sampul});
  final int id;
  final String judul;
  final String? kategori;
  final String? lokasi;
  final DateTime? bulan;
  final List<String> foto;
  final String? sampul;
}

/// Paket fotografer: harga tetap, durasi, dan jumlah foto edit (RULES 2).
class Paket {
  const Paket({required this.id, required this.kategoriId, required this.nama, required this.harga, required this.jam, required this.fotoEdit, this.keterangan, this.aktif = true, this.diperiksa = false, this.mintaUbah});

  factory Paket.dariJson(Map<String, dynamic> j) => Paket(
    id: _int(j['id']),
    kategoriId: _int(j['category_id']),
    nama: j['name'] as String,
    harga: _int(j['price']),
    jam: _int(j['duration_hours']),
    fotoEdit: _int(j['edit_count']),
    keterangan: _opsi<String>(j['note']),
    aktif: j['is_active'] != false,
    diperiksa: j['review_status'] == 'diperiksa',
    mintaUbah: j['review_status'] == 'minta_ubah' ? (_opsi<String>(j['review_note']) ?? '') : null,
  );

  final int id;
  final int kategoriId;
  final String nama;
  final int harga;
  final int jam;
  final int fotoEdit;
  final String? keterangan;
  final bool aktif;
  final bool diperiksa;

  /// Alasan admin dari antrean Periksa paket; null kalau tidak diminta ubah.
  final String? mintaUbah;

  /// "3 jam, 45 foto edit, 2 lokasi"
  String get rincian => ['$jam jam', '$fotoEdit foto edit', ?keterangan].join(', ');
}

/// Paket satu kategori di tab Paket profil fotografer.
class GrupPaket {
  const GrupPaket({required this.kategoriId, required this.kategori, required this.hargaMulai, required this.paket});

  factory GrupPaket.dariJson(Map<String, dynamic> j) => GrupPaket(
    kategoriId: _int(j['category_id']),
    kategori: j['category'] as String,
    hargaMulai: _int(j['price_from']),
    paket: [for (final x in (j['packages'] as List? ?? const [])) Paket.dariJson(Map<String, dynamic>.from(x as Map))],
  );

  final int kategoriId;
  final String kategori;
  final int hargaMulai;
  final List<Paket> paket;
}

class ProfilFotografer {
  const ProfilFotografer({
    required this.kartu,
    this.bio,
    required this.pengalamanTahun,
    this.gaya,
    required this.jumlahSesi,
    required this.linkBagikan,
    required this.fotoSampul,
    required this.paket,
    required this.album,
    required this.alat,
    required this.sebaranRating,
    this.jumlahUlasanFoto = 0,
  });

  factory ProfilFotografer.dariJson(Map<String, dynamic> j) {
    final ringkasan = Map<String, dynamic>.from(j['reviews_summary'] as Map? ?? const {});
    final sebaran = Map<String, dynamic>.from(ringkasan['distribution'] as Map? ?? const {});
    return ProfilFotografer(
      kartu: KartuFotografer.dariJson(j),
      bio: _opsi<String>(j['bio']),
      pengalamanTahun: _int(j['experience_years']),
      gaya: _opsi<String>(j['style']),
      jumlahSesi: _int(j['sessions_done']),
      linkBagikan: j['share_url'] as String? ?? '',
      fotoSampul: [for (final f in (j['header_photos'] as List? ?? const [])) '$f'],
      paket: [for (final g in (j['packages'] as List? ?? const [])) GrupPaket.dariJson(Map<String, dynamic>.from(g as Map))],
      album: [
        for (final a in (j['albums'] as List? ?? const []))
          Album(
            id: _int(a['id']),
            judul: a['title'] as String,
            kategori: _opsi<String>(a['category']),
            lokasi: _opsi<String>(a['location']),
            bulan: a['taken_month'] == null ? null : DateTime.tryParse('${a['taken_month']}'),
            foto: [for (final f in a['photos'] as List) '${f['url']}'],
            sampul: _opsi<String>(a['cover_url']),
          ),
      ],
      alat: [for (final e in (j['equipment'] as List? ?? const [])) (jenis: e['type'] as String, nama: e['name'] as String)],
      sebaranRating: {
        for (final b in [5, 4, 3, 2, 1]) b: _int(sebaran['$b']),
      },
      jumlahUlasanFoto: _int(ringkasan['with_photos']),
    );
  }

  final KartuFotografer kartu;
  final String? bio;
  final int pengalamanTahun;
  final String? gaya;
  final int jumlahSesi;
  final String linkBagikan;
  final List<String> fotoSampul;
  final List<GrupPaket> paket;

  List<Paket> get semuaPaket => [for (final g in paket) ...g.paket];
  final List<Album> album;
  final List<({String jenis, String nama})> alat;
  final Map<int, int> sebaranRating;

  /// Jumlah ulasan yang punya foto, untuk chip "Dengan foto".
  final int jumlahUlasanFoto;

  String get namaDepan => kartu.nama.split(' ').first;
}

class Ulasan {
  const Ulasan({required this.id, required this.nama, this.paket, this.tanggalSesi, required this.rating, this.isi, this.balasan, this.foto = const []});

  factory Ulasan.dariJson(Map<String, dynamic> j) => Ulasan(
    id: _int(j['id']),
    nama: j['customer_name'] as String? ?? 'Pelanggan Ciis',
    paket: _opsi<String>(j['package']),
    tanggalSesi: j['event_date'] == null ? null : DateTime.tryParse('${j['event_date']}'),
    rating: _int(j['rating']),
    isi: _opsi<String>(j['body']),
    balasan: _opsi<String>(j['reply']),
    foto: [for (final f in (j['photos'] as List? ?? const [])) '$f'],
  );

  final int id;
  final String nama;
  final String? paket;
  final DateTime? tanggalSesi;
  final int rating;
  final String? isi;
  final String? balasan;
  final List<String> foto;
}

/// Status satu tanggal di kalender ketersediaan (C037).
enum StatusTanggal { kosong, hampirPenuh, penuh, libur, tidakBisa }

StatusTanggal statusTanggalDari(String s) => switch (s) {
  'kosong' => StatusTanggal.kosong,
  'hampir_penuh' => StatusTanggal.hampirPenuh,
  'penuh' => StatusTanggal.penuh,
  'libur' => StatusTanggal.libur,
  _ => StatusTanggal.tidakBisa,
};

/// Banner Beranda. `aksi`: hasil, kategori (nilai = id kategori), akhir_pekan, link (nilai = URL).
class BannerBeranda {
  const BannerBeranda({required this.judul, this.isi, required this.gambar, required this.aksi, this.nilai, required this.tombol});
  factory BannerBeranda.dariJson(Map<String, dynamic> j) => BannerBeranda(
    judul: j['title'] as String,
    isi: j['body'] as String?,
    gambar: j['image_url'] as String,
    aksi: j['action'] as String,
    nilai: j['action_value'] as String?,
    tombol: j['button_label'] as String,
  );
  final String judul;
  final String? isi;
  final String gambar;
  final String aksi;
  final String? nilai;
  final String tombol;
}
