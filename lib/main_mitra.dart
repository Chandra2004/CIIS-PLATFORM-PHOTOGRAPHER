import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/aplikasi.dart';
import 'app/flavor.dart';

void main() {
  KonfigurasiFlavor.aktif = const KonfigurasiFlavor(
    flavor: Flavor.mitra,
    namaAplikasi: 'Ciis Mitra',
    alamatApi: String.fromEnvironment('ALAMAT_API', defaultValue: 'http://10.0.2.2:8000/api/v1'),
  );
  runApp(const ProviderScope(child: AplikasiCiis()));
}
