import 'package:ciis_app/features/cari/model_cari.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hasil pencarian membaca halaman terakhir dari meta, bawaannya 1', () {
    Map<String, dynamic> json(Map<String, dynamic> meta) => {'data': [], 'featured': [], 'meta': meta};

    expect(HasilCari.dariJson(json({'total': 23, 'last_page': 2})).halamanTerakhir, 2);
    expect(HasilCari.dariJson(json({'total': 3})).halamanTerakhir, 1);
  });
}
