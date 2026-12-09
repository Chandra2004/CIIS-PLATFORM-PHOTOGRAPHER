/// Data pesanan dan pembayaran (API.md bagian 4 dan 8).
library;

int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
DateTime? _waktu(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

class Pesanan {
  const Pesanan({
    required this.kode,
    required this.status,
    required this.labelStatus,
    required this.fotografer,
    this.pelanggan,
    required this.namaPaket,
    this.keteranganPaket,
    this.kategori,
    required this.tanggal,
    required this.jamMulai,
    required this.jamSelesai,
    required this.lamaJam,
    required this.lokasi,
    this.catatan,
    required this.bolehPortofolio,
    required this.hargaPaket,
    required this.potongan,
    this.kodeVoucher,
    required this.total,
    this.pendapatan,
    required this.jatahEdit,
    this.bayarSebelum,
    this.konfirmasiSebelum,
    this.alasanBatal,
    this.bayar,
  });

  factory Pesanan.dariJson(Map<String, dynamic> j) {
    final f = Map<String, dynamic>.from(j['photographer'] as Map);
    final c = j['customer'] as Map?;
    final b = j['payment'] as Map?;
    final paket = Map<String, dynamic>.from(j['package'] as Map? ?? const {});
    return Pesanan(
      kode: j['code'] as String,
      status: j['status'] as String,
      labelStatus: j['status_label'] as String? ?? '',
      fotografer: (
        id: _int(f['id']),
        slug: f['slug'] as String,
        nama: f['name'] as String,
        namaPendek: (f['short_name'] ?? f['name']) as String,
        sampul: f['cover_url'] as String?,
        manual: f['booking_mode'] == 'manual',
      ),
      pelanggan: c == null ? null : (nama: c['name'] as String, sejak: _waktu(c['since']), jumlahPesanan: _int(c['orders_count'])),
      namaPaket: (paket['name'] ?? 'Paket') as String,
      keteranganPaket: paket['note'] as String?,
      kategori: j['category'] as String?,
      tanggal: DateTime.parse(j['event_date'] as String),
      jamMulai: j['start_time'] as String,
      jamSelesai: j['end_time'] as String,
      lamaJam: _int(j['duration_hours']),
      lokasi: j['location_text'] as String,
      catatan: j['note'] as String?,
      bolehPortofolio: j['portfolio_allowed'] == true,
      hargaPaket: _int(paket['price']),
      potongan: _int(j['discount']),
      kodeVoucher: j['voucher_code'] as String?,
      total: _int(j['total']),
      pendapatan: j['earnings'] == null ? null : _int(j['earnings']),
      jatahEdit: _int(j['edit_quota']),
      bayarSebelum: _waktu(j['pay_before']),
      konfirmasiSebelum: _waktu(j['confirm_before']),
      alasanBatal: j['cancel_reason'] as String?,
      bayar: b == null
          ? null
          : (
              status: b['status'] as String,
              metode: b['method'] as String?,
              dibayar: _waktu(b['paid_at']),
              url: b['redirect_url'] as String?,
            ),
    );
  }

  final String kode;

  /// menunggu_pembayaran, menunggu_konfirmasi, terjadwal, kedaluwarsa, dibatalkan, dan status hari sesi (Tahap 2).
  final String status;
  final String labelStatus;
  final ({int id, String slug, String nama, String namaPendek, String? sampul, bool manual}) fotografer;
  final ({String nama, DateTime? sejak, int jumlahPesanan})? pelanggan;
  /// Salinan paket saat dipesan; ubah paket tidak mengubah pesanan ini.
  final String namaPaket;
  final String? keteranganPaket;
  final String? kategori;
  final DateTime tanggal;
  final String jamMulai;
  final String jamSelesai;
  final int lamaJam;
  final String lokasi;
  final String? catatan;
  final bool bolehPortofolio;
  final int hargaPaket;
  final int potongan;
  final String? kodeVoucher;
  final int total;
  final int? pendapatan;
  final int jatahEdit;
  final DateTime? bayarSebelum;
  final DateTime? konfirmasiSebelum;
  final String? alasanBatal;

  /// status: pending (belum ada hasil), settlement, deny, expire. metode terisi setelah penyedia mengirim kabar.
  final ({String status, String? metode, DateTime? dibayar, String? url})? bayar;

  bool get menungguBayar => status == 'menunggu_pembayaran';

  /// Penyedia sudah memberi kabar "pending" (misalnya transfer VA belum masuk): Pembayaran sedang diproses (C134).
  bool get sedangDiproses => menungguBayar && bayar?.status == 'pending' && bayar?.metode != null;
  bool get bayarDitolak => menungguBayar && bayar?.status == 'deny';
}

/// Voucher di lembar Pilih voucher (C180).
class PilihanVoucher {
  const PilihanVoucher({
    required this.kode,
    required this.label,
    required this.jenis,
    required this.nilai,
    required this.minimal,
    required this.bisaDipakai,
    this.alasan,
  });

  factory PilihanVoucher.dariJson(Map<String, dynamic> j) => PilihanVoucher(
    kode: j['code'] as String,
    label: j['label'] as String,
    jenis: j['type'] as String,
    nilai: _int(j['value']),
    minimal: _int(j['min_order']),
    bisaDipakai: j['usable'] == true,
    alasan: j['reason'] as String?,
  );

  final String kode;
  final String label;
  final String jenis; // rupiah, persen
  final int nilai;
  final int minimal;
  final bool bisaDipakai;
  final String? alasan;

  int potongan(int subtotal) => jenis == 'persen' ? (subtotal * nilai ~/ 100) : (nilai > subtotal ? subtotal : nilai);
}

/// Isian form pesanan (C041), dikirim ke /orders/quote dan /orders.
class IsianPesanan {
  const IsianPesanan({
    required this.idFotografer,
    required this.slug,
    required this.idPaket,
    required this.tanggal,
    required this.jamMulai,
    this.kodeVoucher,
    this.lokasi = '',
    this.catatan,
    this.bolehPortofolio = true,
    this.lat,
    this.lng,
  });

  final int idFotografer;
  final String slug;
  final int idPaket;
  final DateTime tanggal;
  final String jamMulai;
  final String? kodeVoucher;
  final String lokasi;
  final String? catatan;
  final bool bolehPortofolio;

  /// Titik dari Pilih di peta; kosong kalau lokasi hanya diketik.
  final double? lat;
  final double? lng;

  Map<String, dynamic> keJson() => {
    'photographer_id': idFotografer,
    'package_id': idPaket,
    'date': '${tanggal.year}-${tanggal.month.toString().padLeft(2, '0')}-${tanggal.day.toString().padLeft(2, '0')}',
    'start_time': jamMulai,
    'voucher_code': ?kodeVoucher,
    'location_text': lokasi,
    if ((catatan ?? '').trim().isNotEmpty) 'note': catatan!.trim(),
    'portfolio_allowed': bolehPortofolio,
    'lat': ?lat,
    'lng': ?lng,
  };
}

/// Rincian dari /orders/quote (C191): harga paket dikurangi voucher.
class Rincian {
  const Rincian(this.namaPaket, this.hargaPaket, this.lamaJam, this.potongan, this.total, this.jatahEdit, this.jamSelesai, this.labelVoucher, {this.keteranganPaket, this.aturanBatal, this.metodeTerakhir});
  factory Rincian.dariJson(Map<String, dynamic> j) {
    final paket = Map<String, dynamic>.from(j['package'] as Map? ?? const {});
    return Rincian(
      (paket['name'] ?? 'Paket') as String,
      _int(j['package_price']),
      _int(j['duration']),
      _int(j['discount']),
      _int(j['total']),
      _int(j['edit_quota']),
      j['end_time'] as String,
      (j['voucher'] as Map?)?['label'] as String?,
      keteranganPaket: paket['note'] as String?,
      aturanBatal: j['cancel_rule'] as String?,
      metodeTerakhir: j['last_payment_method'] as String?,
    );
  }
  final String namaPaket;

  /// Satu baris aturan batal, misalnya "Batal sampai 14 Nov, uang kembali penuh."
  final String? aturanBatal;

  /// Kode metode Midtrans terakhir (qris, gopay, bank_transfer, ...); null untuk pelanggan baru.
  final String? metodeTerakhir;
  final String? keteranganPaket;
  final int hargaPaket;
  final int lamaJam;
  final int potongan;
  final int total;
  final int jatahEdit;
  final String jamSelesai;
  final String? labelVoucher;
}
