/// Akun yang sedang masuk (balasan GET /me).
class Pengguna {
  const Pengguna({
    required this.id,
    required this.nomorTampil,
    this.nama,
    this.email,
    required this.emailTerverifikasi,
    required this.profilLengkap,
    this.statusPengajuan,
  });

  factory Pengguna.dariJson(Map<String, dynamic> j) => Pengguna(
    id: j['id'] as int,
    nomorTampil: j['phone_display'] as String? ?? '',
    nama: j['name'] as String?,
    email: j['email'] as String?,
    emailTerverifikasi: j['email_verified'] as bool? ?? false,
    profilLengkap: j['profile_complete'] as bool? ?? false,
    statusPengajuan: (j['photographer'] as Map?)?['application_status'] as String?,
  );

  final int id;
  final String nomorTampil;
  final String? nama;
  final String? email;
  final bool emailTerverifikasi;
  final bool profilLengkap;

  /// Null kalau belum pernah mengajukan diri sebagai fotografer.
  final String? statusPengajuan;
}
