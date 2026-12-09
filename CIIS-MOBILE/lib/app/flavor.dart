/// Dua aplikasi dari satu proyek: Ciis (pelanggan) dan Ciis Mitra (fotografer).
enum Flavor { ciis, mitra }

class KonfigurasiFlavor {
  const KonfigurasiFlavor({required this.flavor, required this.namaAplikasi, required this.alamatApi});

  final Flavor flavor;
  final String namaAplikasi;

  /// Alamat API. Lokal: emulator Android membuka laptop lewat 10.0.2.2.
  final String alamatApi;

  static late KonfigurasiFlavor aktif;
}
