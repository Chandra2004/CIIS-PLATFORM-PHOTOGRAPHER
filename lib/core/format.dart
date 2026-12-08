/// Format tanggal dan uang dalam bahasa Indonesia tanpa paket tambahan.
library;

const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

/// Rp200.000
String rupiah(num nilai) {
  final s = nilai.round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '${nilai < 0 ? '-' : ''}Rp$b';
}

String namaHari(DateTime t) => _hari[t.weekday - 1];
String namaBulan(int bulan) => _bulan[bulan - 1];
String namaBulanPendek(int bulan) => _bulan[bulan - 1].substring(0, 3);

/// Sabtu, 21 November 2026
String tanggalPanjang(DateTime t) => '${namaHari(t)}, ${t.day} ${namaBulan(t.month)} ${t.year}';

/// Sabtu, 21 November (tahun hanya ditulis kalau bukan tahun ini).
String tanggalTanpaTahun(DateTime t) =>
    t.year == DateTime.now().year ? '${namaHari(t)}, ${t.day} ${namaBulan(t.month)}' : tanggalPanjang(t);

/// Sabtu, 21 Nov
String tanggalSedang(DateTime t) => '${namaHari(t)}, ${t.day} ${namaBulanPendek(t.month)}';

/// 21 Nov
String tanggalPendek(DateTime t) => '${t.day} ${namaBulanPendek(t.month)}';

/// Okt 2026
String bulanTahunPendek(DateTime t) => '${namaBulanPendek(t.month)} ${t.year}';

/// 2026-11-21 untuk API.
String tanggalApi(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// "09:00" menjadi "09.00" (penulisan jam Indonesia).
String jam(String hhmm) => hhmm.substring(0, 5).replaceAll(':', '.');

/// 4,9
String angkaKoma(num n, [int desimal = 1]) => n.toStringAsFixed(desimal).replaceAll('.', ',');

DateTime hariIni() {
  final s = DateTime.now();
  return DateTime(s.year, s.month, s.day);
}
