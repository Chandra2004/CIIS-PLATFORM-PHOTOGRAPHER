/// Galat dari server dengan format API.md: kode untuk logika, pesan untuk ditampilkan apa adanya.
/// Aplikasi tidak pernah menampilkan kode angka HTTP (ALUR 6.7).
class GalatApi implements Exception {
  const GalatApi(this.kode, this.pesan, {this.data = const {}});

  final String kode;
  final String pesan;
  final Map<String, dynamic> data;

  bool get tanpaKoneksi => kode == 'tanpa_koneksi';

  /// Detik yang harus ditunggu, kalau server memberi retry_after.
  int? get tunggu => (data['retry_after'] as num?)?.toInt();

  /// Pesan galat untuk kolom tertentu (422 isian salah).
  String? kolom(String nama) {
    final fields = data['fields'];
    if (fields is Map && fields[nama] is List && (fields[nama] as List).isNotEmpty) return (fields[nama] as List).first as String;
    return null;
  }

  @override
  String toString() => 'GalatApi($kode): $pesan';
}
