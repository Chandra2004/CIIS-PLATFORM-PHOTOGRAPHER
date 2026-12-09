import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/tema.dart';
import '../../core/format.dart';
import '../../ui/ikon.dart';
import '../cari/widget_cari.dart';
import 'model_pesan.dart';
import 'repo_pesan.dart';

/// Metode bayar Tahap 1 (ALUR 3.7), urut seperti layar Pilih metode bayar (C045).
const _metode = [
  (kode: 'qris', nama: 'QRIS', sub: 'Scan pakai aplikasi bank atau e-wallet', logo: 'QRIS', kelompok: 'Disarankan'),
  (kode: 'gopay', nama: 'GoPay', sub: 'Langsung buka aplikasi GoPay', logo: 'GoPay', kelompok: 'E-wallet'),
  (
    kode: 'bca',
    nama: 'BCA Virtual Account',
    sub: 'Dicek otomatis, tanpa kirim bukti transfer',
    logo: 'BCA',
    kelompok: 'Transfer virtual account',
  ),
  (
    kode: 'bni',
    nama: 'BNI Virtual Account',
    sub: 'Dicek otomatis, tanpa kirim bukti transfer',
    logo: 'BNI',
    kelompok: 'Transfer virtual account',
  ),
  (
    kode: 'bri',
    nama: 'BRI Virtual Account',
    sub: 'Dicek otomatis, tanpa kirim bukti transfer',
    logo: 'BRI',
    kelompok: 'Transfer virtual account',
  ),
  (
    kode: 'mandiri',
    nama: 'Mandiri Virtual Account',
    sub: "Bayar lewat menu Multipayment Livin'",
    logo: 'mandiri',
    kelompok: 'Transfer virtual account',
  ),
];

/// Metode yang tersedia; metode lama (misalnya bank_transfer dari Snap) diganti QRIS.
String metodeTersedia(String? kode) => _metode.any((m) => m.kode == kode) ? kode! : 'qris';

String namaMetode(String kode) => _metode.where((m) => m.kode == kode).firstOrNull?.nama ?? kode;

/// Buka Pilih metode bayar (C045). Balasan: kode metode yang dipilih, atau null kalau ditutup.
Future<String?> pilihMetode(BuildContext context, String terpilih) =>
    Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _LayarPilihMetode(terpilih)));

class _LayarPilihMetode extends StatefulWidget {
  const _LayarPilihMetode(this.awal);
  final String awal;
  @override
  State<_LayarPilihMetode> createState() => _LayarPilihMetodeState();
}

class _LayarPilihMetodeState extends State<_LayarPilihMetode> {
  late String _pilih = metodeTersedia(widget.awal);

  @override
  Widget build(BuildContext context) {
    final isi = <Widget>[];
    String? kelompok;
    for (final m in _metode) {
      if (m.kelompok != kelompok) {
        kelompok = m.kelompok;
        isi.add(
          Padding(
            padding: EdgeInsets.only(top: isi.isEmpty ? 8 : 20, bottom: 8),
            child: Text(m.kelompok, style: gaya(13, FontWeight.w700, warna: CiisWarna.teksKedua)),
          ),
        );
      }
      final dipilih = m.kode == _pilih;
      isi.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: dipilih ? const Color(0xFFFFFBEA) : CiisWarna.latar,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: dipilih ? CiisWarna.tinta : CiisWarna.garis, width: dipilih ? 2 : 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => _pilih = m.kode),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: dipilih ? CiisWarna.latar : CiisWarna.permukaanHalus,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(m.logo, style: gaya(m.logo.length > 5 ? 9 : 10, FontWeight.w900)),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.nama, style: gaya(14, FontWeight.w800)),
                          Text(m.sub, style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
                        ],
                      ),
                    ),
                    Icon(
                      dipilih ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: dipilih ? CiisWarna.tinta : const Color(0xFFC9C9CF),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    isi.add(
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text('Total sama untuk semua metode. Tanpa biaya tambahan.', style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Ikon.panahKiri), tooltip: 'Kembali'),
        title: Text('Pilih metode bayar', style: gaya(17, FontWeight.w900)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 0, CiisJarak.tepiLayar, CiisJarak.lg), children: isi),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: CiisWarna.garis)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(CiisJarak.tepiLayar),
            child: FilledButton(onPressed: () => Navigator.pop(context, _pilih), child: Text('Pakai ${namaMetode(_pilih)}')),
          ),
        ),
      ),
    );
  }
}

/// Judul layar bayar per metode (C046, C047, C048).
String judulBayar(String? metode) => switch (metode) {
  'qris' => 'Bayar dengan QRIS',
  'gopay' => 'Bayar dengan GoPay',
  'mandiri' => 'Transfer Mandiri VA', // nama lengkap terpotong di layar 412 dp
  'bca' || 'bni' || 'bri' => 'Transfer ${metode!.toUpperCase()} Virtual Account',
  _ => 'Pembayaran',
};

/// Isi layar bayar: total + hitung mundur, lalu QR (C046), nomor VA dan cara bayar (C047), atau GoPay (C048).
class PetunjukBayarIsi extends StatelessWidget {
  const PetunjukBayarIsi({
    super.key,
    required this.p,
    required this.sisa,
    required this.mengecek,
    required this.onSudahBayar,
    required this.onGantiMetode,
  });
  final Pesanan p;
  final String sisa;
  final bool mengecek;
  final VoidCallback onSudahBayar;
  final VoidCallback onGantiMetode;

  @override
  Widget build(BuildContext context) {
    final metode = p.bayar?.metode;
    final t = p.bayar?.petunjuk;
    if (t == null) {
      // Tagihan lama (misalnya dibuat sebelum Core API) tanpa petunjuk: buat tagihan baru dari Pilih metode.
      return Padding(
        padding: const EdgeInsets.all(CiisJarak.tepiLayar),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pilih cara bayar', textAlign: TextAlign.center, style: gaya(20, FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'Bayar ${rupiah(p.total)} dalam $sisa supaya jammu tidak dilepas.',
              textAlign: TextAlign.center,
              style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: mengecek ? null : onGantiMetode, child: const Text('Pilih metode bayar')),
          ],
        ),
      );
    }
    final gopay = metode == 'gopay';
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, CiisJarak.lg),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.kartuKecil)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Total bayar', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                          Text(rupiah(p.total), style: gaya(28, FontWeight.w900)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(color: CiisWarna.kuningMuda, borderRadius: BorderRadius.circular(16)),
                      child: Text('Bayar dalam $sisa', style: gaya(13, FontWeight.w800)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ...switch (metode) {
                'qris' => _qris(context, t),
                'gopay' => _gopay(t),
                _ => _va(context, metode, t),
              },
              if (t.simulasiUrl != null)
                TextButton(onPressed: () => bukaSimulasiBayar(t.simulasiUrl!), child: const Text('Simulasi bayar (server lokal)')),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 8, CiisJarak.tepiLayar, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (metode == 'qris' && t.qrUrl != null) ...[
                  OutlinedButton(onPressed: () => _simpanQr(context, t.qrUrl!), child: const Text('Simpan gambar QR')),
                  const SizedBox(height: 12),
                ],
                if (gopay) ...[
                  OutlinedButton(onPressed: mengecek ? null : onSudahBayar, child: const Text('Saya sudah bayar')),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: t.deeplink == null ? null : () => launchUrl(Uri.parse(t.deeplink!), mode: LaunchMode.externalApplication),
                    child: const Text('Buka GoPay'),
                  ),
                ] else
                  FilledButton(
                    onPressed: mengecek ? null : onSudahBayar,
                    child: mengecek
                        ? const SizedBox(width: 24, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Text('Saya sudah bayar'),
                  ),
                TextButton(
                  onPressed: onGantiMetode,
                  child: Text('Ganti metode', style: gaya(15, FontWeight.w700, warna: CiisWarna.teksKedua)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _kotakQr(String? url, double ukuran) => Center(
    child: Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        border: Border.all(color: CiisWarna.garis),
        borderRadius: BorderRadius.circular(CiisSudut.kartu),
      ),
      child: SizedBox.square(
        dimension: ukuran,
        child: url == null
            ? Center(
                child: Text('QR tidak tersedia', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
              )
            : Image.network(
                url,
                fit: BoxFit.contain,
                loadingBuilder: (_, anak, muat) => muat == null ? anak : const Center(child: CircularProgressIndicator()),
                errorBuilder: (_, _, _) => Center(
                  child: Text(
                    'QR gagal dimuat. Tarik ulang atau ganti metode.',
                    textAlign: TextAlign.center,
                    style: gaya(13, FontWeight.w600),
                  ),
                ),
              ),
      ),
    ),
  );

  List<Widget> _qris(BuildContext context, PetunjukBayar t) => [
    Center(child: Text('QRIS · Ciis', style: gaya(14, FontWeight.w900))),
    const SizedBox(height: 12),
    _kotakQr(t.qrUrl, 220),
    const SizedBox(height: 16),
    Text(
      'Scan pakai aplikasi bank atau e-wallet apa saja. Halaman ini pindah sendiri setelah pembayaran masuk.',
      textAlign: TextAlign.center,
      style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
    ),
  ];

  List<Widget> _gopay(PetunjukBayar t) => [
    Text('Bayar di aplikasi GoPay', textAlign: TextAlign.center, style: gaya(18, FontWeight.w800)),
    const SizedBox(height: 8),
    Text(
      'Tekan Buka GoPay, cek totalnya, lalu masukkan PIN. Setelah itu kamu kembali ke Ciis.',
      textAlign: TextAlign.center,
      style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
    ),
    const Divider(height: 40),
    Text('GoPay ada di HP lain?', textAlign: TextAlign.center, style: gaya(15, FontWeight.w800)),
    const SizedBox(height: 12),
    _kotakQr(t.qrUrl, 170),
    const SizedBox(height: 12),
    Text(
      'Scan QR ini dari aplikasi Gojek atau GoPay.',
      textAlign: TextAlign.center,
      style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua),
    ),
  ];

  List<Widget> _va(BuildContext context, String? metode, PetunjukBayar t) {
    final mandiri = metode == 'mandiri';
    Widget baris(String label, String nilai, {bool besar = true}) => Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
              // Nomor VA sandbox bisa sampai 23 digit: dikecilkan supaya tetap satu baris.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(nilai, style: gaya(besar ? 20 : 16, FontWeight.w900)),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: nilai.replaceAll(RegExp(r'[^0-9]'), '')));
            if (context.mounted) tampilPesan(context, '$label disalin.');
          },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text('Salin', style: gaya(14, FontWeight.w800).copyWith(decoration: TextDecoration.underline)),
          ),
        ),
      ],
    );
    final cara = _caraBayar(metode);
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: CiisWarna.garis),
          borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
        ),
        child: Column(
          children: [
            if (mandiri) ...[
              baris('Kode perusahaan', t.kodePerusahaan ?? '-', besar: false),
              const Divider(height: 24),
              baris('Kode bayar', _kelompok(t.kodeBayar ?? '-')),
            ] else
              baris('Nomor virtual account', _kelompok(t.nomorVa ?? '-')),
            const Divider(height: 24),
            baris('Total transfer', rupiah(p.total), besar: false),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Transfer tepat ${rupiah(p.total)} supaya terbaca otomatis. Tidak perlu kirim bukti transfer.',
        style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua),
      ),
      const SizedBox(height: 20),
      Text('Cara bayar', style: gaya(15, FontWeight.w800)),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          border: Border.all(color: CiisWarna.garis),
          borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final (i, (saluran, langkah)) in cara.indexed)
              ExpansionTile(
                initiallyExpanded: i == 0,
                shape: const Border(),
                collapsedShape: i == cara.length - 1 ? const Border() : const Border(bottom: BorderSide(color: CiisWarna.garis)),
                title: Text(saluran, style: gaya(14, FontWeight.w800)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedAlignment: Alignment.centerLeft,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (n, l) in langkah.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('${n + 1}. $l', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                    ),
                ],
              ),
          ],
        ),
      ),
    ];
  }
}

/// Angka panjang dibagi per 4 digit supaya mudah dibaca dan diketik.
String _kelompok(String s) => s.replaceAllMapped(RegExp(r'.{4}(?!$)'), (m) => '${m[0]} ');

List<(String, List<String>)> _caraBayar(String? bank) => switch (bank) {
  'bca' => [
    (
      'm-BCA (BCA mobile)',
      [
        'Buka m-BCA, pilih m-Transfer.',
        'Pilih BCA Virtual Account.',
        'Masukkan nomor virtual account di atas.',
        'Cek nama Ciis dan totalnya, lalu masukkan PIN.',
      ],
    ),
    (
      'ATM BCA',
      [
        'Pilih Transaksi Lainnya, lalu Transfer.',
        'Pilih Ke Rek BCA Virtual Account.',
        'Masukkan nomor virtual account, lalu Benar.',
        'Cek totalnya, lalu pilih Ya.',
      ],
    ),
  ],
  'bni' => [
    (
      'BNI Mobile Banking',
      [
        'Buka BNI Mobile Banking, pilih Transfer.',
        'Pilih Virtual Account Billing.',
        'Masukkan nomor virtual account di atas.',
        'Cek totalnya, lalu masukkan password transaksi.',
      ],
    ),
    (
      'ATM BNI',
      [
        'Pilih Menu Lain, lalu Transfer.',
        'Pilih Virtual Account Billing.',
        'Masukkan nomor virtual account, lalu Benar.',
        'Cek totalnya, lalu Ya.',
      ],
    ),
  ],
  'bri' => [
    (
      'BRImo',
      ['Buka BRImo, pilih BRIVA.', 'Pilih Pembayaran Baru.', 'Masukkan nomor virtual account di atas.', 'Cek totalnya, lalu masukkan PIN.'],
    ),
    (
      'ATM BRI',
      [
        'Pilih Transaksi Lain, lalu Pembayaran.',
        'Pilih Lainnya, lalu BRIVA.',
        'Masukkan nomor virtual account, lalu Benar.',
        'Cek totalnya, lalu Ya.',
      ],
    ),
  ],
  _ => [
    (
      "Livin' by Mandiri",
      [
        'Buka Livin\', pilih Bayar, lalu E-Commerce atau Multipayment.',
        'Cari Midtrans, atau masukkan kode perusahaan di atas.',
        'Masukkan kode bayar.',
        'Cek totalnya, lalu masukkan PIN.',
      ],
    ),
    (
      'ATM Mandiri',
      [
        'Pilih Bayar/Beli, lalu Lainnya, lalu Multi Payment.',
        'Masukkan kode perusahaan, lalu Benar.',
        'Masukkan kode bayar, lalu Benar.',
        'Cek totalnya, tekan 1, lalu Ya.',
      ],
    ),
  ],
};

/// shortcut: gambar QR dibagikan lewat lembar bagikan Android (Simpan ke Files/Drive/galeri yang terpasang);
/// simpan langsung ke galeri butuh paket baru, tambahkan kalau pengguna memintanya.
Future<void> _simpanQr(BuildContext context, String url) async {
  try {
    final r = await Dio().get<List<int>>(url, options: Options(responseType: ResponseType.bytes));
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(Uint8List.fromList(r.data!), mimeType: 'image/png', name: 'qris-ciis.png')],
        fileNameOverrides: ['qris-ciis.png'],
      ),
    );
  } catch (_) {
    if (context.mounted) tampilPesan(context, 'Gambar QR belum bisa disimpan. Coba lagi.');
  }
}
