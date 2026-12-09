import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/galat.dart';
import '../../ui/ikon.dart';
import '../auth/sesi.dart';
import '../cari/widget_cari.dart';
import '../kenal/tur.dart';
import '../pesan/layar_bayar.dart';
import '../pesan/model_pesan.dart';
import 'layar_siap.dart';

final repoMitraProvider = Provider<RepoMitra>((ref) => RepoMitra(ref));

/// Pesanan di Ciis Mitra (API.md bagian 8).
class RepoMitra {
  RepoMitra(this._ref);
  final Ref _ref;
  Dio get _api => _ref.read(apiProvider);

  Future<BerandaMitra> beranda() async {
    final d = await minta(() => _api.get('/mitra/home'));
    Pesanan ps(Object? j) => Pesanan.dariJson(Map<String, dynamic>.from(j! as Map));
    final st = Map<String, dynamic>.from(d['stats'] as Map);
    return BerandaMitra(
      online: d['is_online'] == true,
      balasanOtomatisNyala: d['auto_reply_offline_on'] != false,
      balasanOtomatis: d['auto_reply_offline'] as String? ?? '',
      berikutnya: d['next_session'] == null ? null : ps(d['next_session']),
      sesiMingguIni: st['sessions_this_week'] as int? ?? 0,
      perluKirimFoto: st['need_photos'] as int? ?? 0,
      chatBaru: st['new_chats'] as int? ?? 0,
      menungguJawaban: [for (final o in d['awaiting'] as List) ps(o)],
      pesananBaru: [for (final o in d['new_orders'] as List) ps(o)],
    );
  }

  Future<void> simpanBalasanOtomatis({required bool online, required bool nyala, required String isi}) => minta(
    () => _api.put('/mitra/status', data: {'is_online': online, 'auto_reply_offline_on': nyala, 'auto_reply_offline': isi}),
  );

  Future<bool> ubahOnline(bool online) async =>
      (await minta(() => _api.put('/mitra/status', data: {'is_online': online})))['is_online'] == true;

  Future<({Pesanan pesanan, List<String> alasan})> detail(String kode) async {
    final d = await mintaUtuh(() => _api.get('/mitra/orders/$kode'));
    return (
      pesanan: Pesanan.dariJson(Map<String, dynamic>.from(d['data'] as Map)),
      alasan: [for (final a in ((d['meta'] as Map?)?['reject_reasons'] as List? ?? const [])) '$a'],
    );
  }

  Future<Pesanan> setujui(String kode) async => Pesanan.dariJson(await minta(() => _api.post('/mitra/orders/$kode/confirm')));
  Future<Pesanan> tolak(String kode, String alasan) async =>
      Pesanan.dariJson(await minta(() => _api.post('/mitra/orders/$kode/reject', data: {'reason': alasan})));
}

class BerandaMitra {
  const BerandaMitra({
    required this.online,
    required this.balasanOtomatisNyala,
    required this.balasanOtomatis,
    this.berikutnya,
    required this.sesiMingguIni,
    required this.perluKirimFoto,
    required this.chatBaru,
    required this.menungguJawaban,
    required this.pesananBaru,
  });
  final bool online;
  final bool balasanOtomatisNyala;
  final String balasanOtomatis;
  final Pesanan? berikutnya;
  final int sesiMingguIni;
  final int perluKirimFoto;
  final int chatBaru;
  final List<Pesanan> menungguJawaban;
  final List<Pesanan> pesananBaru;
}

final berandaMitraProvider = FutureProvider.autoDispose<BerandaMitra>((ref) => ref.read(repoMitraProvider).beranda());

/// Kerangka Ciis Mitra: menu bawah Pesanan, Jadwal, Chat, Pendapatan, Profil (ALUR 4).
class LayarUtamaMitra extends ConsumerStatefulWidget {
  const LayarUtamaMitra({super.key});
  @override
  ConsumerState<LayarUtamaMitra> createState() => _LayarUtamaMitraState();
}

class _LayarUtamaMitraState extends ConsumerState<LayarUtamaMitra> {
  int _tab = 0;
  final _kunciTab = List.generate(5, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    // Tur singkat sekali setelah pengajuan disetujui (ALUR 2.1 langkah 4).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      tampilkanTurSekali(context, ref, tombolHitam: true, [
        LangkahTur(_kunciTab[0], 'Pesanan masuk di sini', 'Terima, tolak, dan lihat sesi hari ini.'),
        LangkahTur(_kunciTab[1], 'Atur jadwalmu', 'Jam kerja dan tanggal libur menentukan jam kosong di pencarian.'),
        LangkahTur(_kunciTab[3], 'Pendapatanmu', 'Uang sesi cair otomatis setiap Senin. Komisi 5% per pesanan, bebas komisi dengan Pro.'),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    const isi = [
      ('Pesanan', Ikon.struk, Ikon.strukPenuh),
      ('Jadwal', Ikon.kalender, Ikon.kalenderPenuh),
      ('Chat', Ikon.obrolan, Ikon.obrolanPenuh),
      ('Pendapatan', Ikon.dompet, Ikon.dompetPenuh),
      ('Profil', Ikon.orang, Ikon.orangPenuh),
    ];
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [
          TabPesananMitra(),
          SafeArea(
            child: KeadaanLayar(ikon: Ikon.kalender, judul: 'Jadwal', isi: 'Atur jam kerja dan blokir tanggal segera tersedia.'),
          ),
          SafeArea(
            child: KeadaanLayar(ikon: Ikon.obrolan, judul: 'Belum ada percakapan', isi: 'Pertanyaan dari pelanggan akan muncul di sini.'),
          ),
          SafeArea(
            child: KeadaanLayar(ikon: Ikon.dompet, judul: 'Pendapatan', isi: 'Ringkasan pendapatan dan pencairan segera tersedia.'),
          ),
          _TabProfilMitra(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: CiisWarna.latar,
          border: Border(top: BorderSide(color: CiisWarna.garis)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(
              children: [
                for (var i = 0; i < isi.length; i++)
                  Expanded(
                    key: _kunciTab[i],
                    child: InkResponse(
                      onTap: () => setState(() => _tab = i),
                      child: Semantics(
                        selected: _tab == i,
                        label: isi[i].$1,
                        excludeSemantics: true,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(_tab == i ? isi[i].$3 : isi[i].$2, size: 24, color: _tab == i ? CiisWarna.teksUtama : CiisWarna.teksKedua),
                            const SizedBox(height: 4),
                            Text(
                              isi[i].$1,
                              style: gaya(
                                11.5,
                                _tab == i ? FontWeight.w800 : FontWeight.w600,
                                warna: _tab == i ? CiisWarna.teksUtama : CiisWarna.teksKedua,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabProfilMitra extends ConsumerWidget {
  const _TabProfilMitra();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(sesiProvider).pengguna;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(CiisJarak.tepiLayar),
        children: [
          Text('Profil', style: gayaJudul(28)),
          const SizedBox(height: CiisJarak.lg),
          Text(p?.nama ?? '', style: gaya(17, FontWeight.w900)),
          Text(p?.nomorTampil ?? '', style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua)),
          const SizedBox(height: CiisJarak.lg),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Ikon.obrolanTeks),
            title: Text('Balasan otomatis', style: gaya(15, FontWeight.w700)),
            subtitle: Text('Saat Offline atau Istirahat', style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua)),
            trailing: const Icon(Ikon.caretKanan, size: 18),
            onTap: () => context.push('/mitra/balasan-otomatis'),
          ),
          const SizedBox(height: CiisJarak.md),
          OutlinedButton(onPressed: () => ref.read(sesiProvider.notifier).keluar(), child: const Text('Keluar')),
        ],
      ),
    );
  }
}

/// Beranda Pesanan (M028), offline (M205), kosong (M029). Pesanan konfirmasi manual membuka layar penuh (M171).
class TabPesananMitra extends ConsumerStatefulWidget {
  const TabPesananMitra({super.key});
  @override
  ConsumerState<TabPesananMitra> createState() => _TabPesananMitraState();
}

class _TabPesananMitraState extends ConsumerState<TabPesananMitra> with WidgetsBindingObserver {
  Timer? _ulang;
  bool? _online;
  final _sudahTampil = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Notifikasi push belum dipasang: selama aplikasi terbuka, pesanan baru dicek tiap 15 detik.
    _ulang = Timer.periodic(const Duration(seconds: 15), (_) => ref.invalidate(berandaMitraProvider));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ulang?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(berandaMitraProvider);
  }

  Future<void> _ubahOnline(bool nilai) async {
    setState(() => _online = nilai);
    try {
      final hasil = await ref.read(repoMitraProvider).ubahOnline(nilai);
      if (mounted) setState(() => _online = hasil);
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() => _online = !nilai);
        tampilPesan(context, g.pesan);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(berandaMitraProvider, (_, s) {
      // Pesanan masuk layar penuh, sekali per pesanan (M171).
      final baru = s.value?.menungguJawaban.where((p) => !_sudahTampil.contains(p.kode)).firstOrNull;
      if (baru != null) {
        _sudahTampil.add(baru.kode);
        context.push('/mitra/masuk/${baru.kode}');
      }
    });
    final data = ref.watch(berandaMitraProvider);
    final nama = ref.watch(sesiProvider).pengguna?.nama?.split(' ').first ?? '';
    return SafeArea(
      child: RefreshIndicator(
        color: CiisWarna.tinta,
        onRefresh: () async {
          ref.invalidate(berandaMitraProvider);
          await ref.read(berandaMitraProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, CiisJarak.xl),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: CiisWarna.kuningMuda,
                  child: Text(nama.isEmpty ? '?' : nama[0], style: gaya(17, FontWeight.w900)),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text('Halo, $nama', style: gaya(17, FontWeight.w900))),
              ],
            ),
            const SizedBox(height: 16),
            ...data.when(
              loading: () => [const KerangkaDaftar(jumlah: 3, padding: EdgeInsets.zero)],
              error: (e, _) => [SizedBox(height: 420, child: keadaanGagal(e, () => ref.invalidate(berandaMitraProvider)))],
              data: (b) {
                final online = _online ?? b.online;
                return [
                  const KartuSiapTerima(),
                  _KartuOnline(online: online, onUbah: _ubahOnline),
                  const SizedBox(height: 8),
                  if (b.berikutnya != null) _KartuSesi(b.berikutnya!),
                  if (b.berikutnya != null) const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      border: Border.all(color: CiisWarna.garis),
                      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                    ),
                    child: Row(
                      children: [
                        for (final (i, (n, l)) in [
                          (b.sesiMingguIni, 'Sesi minggu ini'),
                          (b.perluKirimFoto, 'Perlu kirim foto'),
                          (b.chatBaru, 'Chat baru'),
                        ].indexed) ...[
                          if (i > 0) Container(width: 1, height: 36, color: CiisWarna.garis),
                          Expanded(
                            child: Column(
                              children: [
                                Text('$n', style: gaya(20, FontWeight.w900)),
                                Text(l, style: gaya(12, FontWeight.w600, warna: CiisWarna.teksKedua)),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (b.pesananBaru.isEmpty && b.berikutnya == null)
                    const SizedBox(
                      height: 320,
                      child: KeadaanLayar(
                        ikon: Ikon.struk,
                        judul: 'Belum ada pesanan',
                        isi: 'Pastikan kamu Online supaya profilmu tampil di pencarian.',
                      ),
                    )
                  else ...[
                    Text('Pesanan baru', style: gayaJudul(19)),
                    const SizedBox(height: 8),
                    if (b.pesananBaru.isEmpty)
                      Text('Belum ada pesanan baru minggu ini.', style: gaya(14, FontWeight.w600, warna: CiisWarna.teksKedua)),
                    for (final p in b.pesananBaru) ...[
                      KartuPesanan(p, untukMitra: true, onTap: () => context.push('/mitra/pesanan/${p.kode}')),
                      const SizedBox(height: 8),
                    ],
                  ],
                ];
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuOnline extends StatelessWidget {
  const _KartuOnline({required this.online, required this.onUbah});
  final bool online;
  final ValueChanged<bool> onUbah;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Material(
      color: online ? CiisWarna.hijauMuda : CiisWarna.permukaanRedup,
      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
      child: InkWell(
        // Seluruh kartu bisa diketuk, bukan hanya sakelarnya.
        borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
        onTap: () => onUbah(!online),
        child: Padding(padding: const EdgeInsets.all(16), child: _isi()),
      ),
    ),
  );

  Widget _isi() => Row(
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: online ? CiisWarna.hijau : CiisWarna.teksKedua, shape: BoxShape.circle),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(online ? 'Online, siap terima pesanan' : 'Offline', style: gaya(15.5, FontWeight.w800)),
            Text(
              online ? 'Profilmu tampil di pencarian' : 'Tidak tampil di pencarian. Pesanan terjadwal tetap jalan.',
              style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
            ),
          ],
        ),
      ),
      Switch(value: online, onChanged: onUbah),
    ],
  );
}

class _KartuSesi extends StatelessWidget {
  const _KartuSesi(this.p);
  final Pesanan p;
  @override
  Widget build(BuildContext context) {
    final hariIniSesi = DateUtils.isSameDay(p.tanggal, DateTime.now());
    return Material(
      color: CiisWarna.permukaanHalus,
      borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
      child: InkWell(
        borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
        onTap: () => context.push('/mitra/pesanan/${p.kode}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      hariIniSesi ? 'Hari ini, sesi berikutnya' : 'Sesi berikutnya, ${tanggalSedang(p.tanggal)}',
                      style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: CiisWarna.latar,
                      borderRadius: BorderRadius.circular(CiisSudut.penuh),
                      border: Border.all(color: CiisWarna.garis),
                    ),
                    child: Text('${jam(p.jamMulai)} sampai ${jam(p.jamSelesai)}', style: gaya(12, FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(p.pelanggan?.nama ?? '', style: gaya(17, FontWeight.w900)),
              Text(
                '${p.namaPaket}, ${p.lamaJam} jam, ${p.jatahEdit} foto edit',
                style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Ikon.pin, size: 15, color: CiisWarna.teksKedua),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p.lokasi,
                      style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _sisaJam(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  return '${s ~/ 3600}:${((s % 3600) ~/ 60).toString().padLeft(2, '0')}';
}

/// Pesanan masuk layar penuh (M171): hitung mundur, nominal, Terima pesanan.
class LayarPesananMasuk extends ConsumerStatefulWidget {
  const LayarPesananMasuk({super.key, required this.kode});
  final String kode;
  @override
  ConsumerState<LayarPesananMasuk> createState() => _LayarPesananMasukState();
}

class _LayarPesananMasukState extends ConsumerState<LayarPesananMasuk> {
  Pesanan? _p;
  Timer? _detik;
  final _bunyi = AudioPlayer();
  bool _memproses = false;

  @override
  void initState() {
    super.initState();
    ref.read(repoMitraProvider).detail(widget.kode).then((d) => mounted ? setState(() => _p = d.pesanan) : null);
    // Bunyi khusus berulang dan getar tiap 2 detik sampai dijawab (layar ditutup). Bunyi memakai jalur
    // nada dering notifikasi, jadi ikut volume dering dan diam saat HP mode senyap.
    _bunyi
      ..setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            usageType: AndroidUsageType.notificationRingtone,
            contentType: AndroidContentType.sonification,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      )
      ..setReleaseMode(ReleaseMode.loop)
      ..play(AssetSource('suara/pesanan-masuk.wav'));
    _detik = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (t.tick.isEven) HapticFeedback.vibrate();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _detik?.cancel();
    _bunyi.dispose();
    super.dispose();
  }

  Future<void> _terima() async {
    setState(() => _memproses = true);
    try {
      await ref.read(repoMitraProvider).setujui(widget.kode);
      ref.invalidate(berandaMitraProvider);
      if (mounted) context.pushReplacement('/mitra/pesanan/${widget.kode}');
    } on GalatApi catch (g) {
      if (mounted) tampilPesan(context, g.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final sisa = p?.konfirmasiSebelum?.difference(DateTime.now()) ?? Duration.zero;
    final putih = CiisWarna.diAtasTinta;
    // Latar gelap: ikon status bar putih.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: CiisWarna.tinta,
        body: SafeArea(
          child: p == null
              ? const Center(child: CircularProgressIndicator(color: CiisWarna.kuning))
              : Padding(
                  padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, CiisJarak.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          decoration: BoxDecoration(color: const Color(0xFF2A2A31), borderRadius: BorderRadius.circular(CiisSudut.penuh)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Ikon.pengeras, size: 14, color: CiisWarna.kuning),
                              const SizedBox(width: 8),
                              Text('Pesanan baru', style: gaya(13, FontWeight.w800, warna: putih)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Center(
                        child: SizedBox(
                          width: 170,
                          height: 170,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CircularProgressIndicator(
                                value: (sisa.inSeconds / const Duration(hours: 2).inSeconds).clamp(0, 1).toDouble(),
                                strokeWidth: 8,
                                color: CiisWarna.kuning,
                                backgroundColor: const Color(0xFF2A2A31),
                              ),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(_sisaJam(sisa), style: ciisAngkaBesar.copyWith(fontSize: 44, color: putih)),
                                  Text('untuk menjawab', style: gaya(12.5, FontWeight.w600, warna: const Color(0xFFB9B9C2))),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        rupiah(p.pendapatan ?? p.total),
                        style: ciisAngkaBesar.copyWith(fontSize: 28, color: putih),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.namaPaket}, ${p.lamaJam} jam, ${p.jatahEdit} foto edit',
                        style: gaya(14.5, FontWeight.w600, warna: const Color(0xFFB9B9C2)),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2A2A31),
                          borderRadius: BorderRadius.circular(CiisSudut.kartuKecil),
                        ),
                        child: Column(
                          children: [
                            for (final (ikon, teks) in [
                              (Ikon.orang, p.pelanggan?.nama ?? ''),
                              (Ikon.kalender, '${tanggalSedang(p.tanggal)}, ${jam(p.jamMulai)} sampai ${jam(p.jamSelesai)}'),
                              (Ikon.pin, p.lokasi),
                            ])
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Icon(ikon, size: 18, color: CiisWarna.kuning),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(teks, style: gaya(14.5, FontWeight.w700, warna: putih)),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _memproses || sisa.isNegative ? null : _terima,
                        style: FilledButton.styleFrom(backgroundColor: CiisWarna.kuning, foregroundColor: CiisWarna.tinta),
                        child: _memproses
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: CiisWarna.tinta),
                              )
                            : const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [Icon(Ikon.centang, size: 18), SizedBox(width: 8), Text('Terima pesanan')],
                              ),
                      ),
                      TextButton(
                        onPressed: () => context.pushReplacement('/mitra/pesanan/${widget.kode}'),
                        child: Text('Lihat detail', style: gaya(15, FontWeight.w700, warna: const Color(0xFFB9B9C2))),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Detail pesanan Mitra: konfirmasi manual (M030), tolak (M031), detail (M032), kedaluwarsa (M127).
class LayarPesananMitra extends ConsumerStatefulWidget {
  const LayarPesananMitra({super.key, required this.kode});
  final String kode;
  @override
  ConsumerState<LayarPesananMitra> createState() => _LayarPesananMitraState();
}

class _LayarPesananMitraState extends ConsumerState<LayarPesananMitra> {
  ({Pesanan pesanan, List<String> alasan})? _d;
  GalatApi? _galat;
  bool _memproses = false;
  Timer? _detik;

  @override
  void initState() {
    super.initState();
    _muat();
    _detik = Timer.periodic(const Duration(seconds: 30), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _detik?.cancel();
    super.dispose();
  }

  Future<void> _muat() async {
    try {
      final d = await ref.read(repoMitraProvider).detail(widget.kode);
      if (mounted) {
        setState(() {
          _d = d;
          _galat = null;
        });
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g);
    }
  }

  Future<void> _jalankan(Future<Pesanan> Function() aksi, String pesan) async {
    setState(() => _memproses = true);
    try {
      final p = await aksi();
      ref.invalidate(berandaMitraProvider);
      if (mounted) {
        setState(() => _d = (pesanan: p, alasan: _d!.alasan));
        tampilPesan(context, pesan);
      }
    } on GalatApi catch (g) {
      if (mounted) {
        tampilPesan(context, g.pesan);
        _muat();
      }
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  Future<void> _tolak() async {
    final alasan = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LembarTolak(alasan: _d!.alasan, namaPelanggan: _d!.pesanan.pelanggan?.nama.split(' ').first ?? 'pelanggan'),
    );
    if (alasan != null) {
      await _jalankan(() => ref.read(repoMitraProvider).tolak(widget.kode, alasan), 'Pesanan ditolak. Uang pelanggan kembali penuh.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _galat == null ? const Center(child: CircularProgressIndicator()) : keadaanGagal(_galat!, _muat),
      );
    }
    final p = d.pesanan;
    final sisa = p.konfirmasiSebelum?.difference(DateTime.now());
    final perluJawab = p.status == 'menunggu_konfirmasi' && sisa != null && !sisa.isNegative;
    final kedaluwarsa = p.status == 'dibatalkan' && p.alasanBatal == 'Fotografer tidak menjawab dalam 2 jam';

    if (kedaluwarsa || (p.status == 'menunggu_konfirmasi' && !perluJawab)) {
      return Scaffold(
        appBar: AppBar(title: Text('Pesanan baru', style: gaya(17, FontWeight.w900))),
        body: KeadaanLayar(
          ikon: Ikon.pengaturWaktu,
          judul: 'Pesanan kedaluwarsa',
          isi:
              'Pesanan ${p.pelanggan?.nama.split(' ').first ?? ''} tidak dikonfirmasi dalam 2 jam. Uang dikembalikan ke pelanggan dan pesanan dibatalkan otomatis.',
          tombol: 'Kembali ke Pesanan',
          onTombol: () => context.go('/beranda'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.canPop() ? context.pop() : context.go('/beranda'),
          icon: const Icon(Ikon.panahKiri),
          tooltip: 'Kembali',
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(perluJawab ? 'Pesanan baru' : 'Detail pesanan', style: gaya(17, FontWeight.w900)),
            Text(
              perluJawab ? 'Perlu jawabanmu' : '${p.namaPaket}, ${tanggalSedang(p.tanggal)}',
              style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
            ),
          ],
        ),
        actions: [
          if (perluJawab)
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: CiisWarna.kuningMuda, borderRadius: BorderRadius.circular(CiisSudut.penuh)),
              child: Row(
                children: [
                  const Icon(Ikon.pengaturWaktu, size: 13),
                  const SizedBox(width: 4),
                  Text('${sisa.inHours} jam ${sisa.inMinutes % 60} mnt', style: gaya(12, FontWeight.w800)),
                ],
              ),
            ),
        ],
      ),
      body: DetailPesananIsi(
        p,
        untukMitra: true,
        bawah: perluJawab
            ? Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Jawab dalam 2 jam. Tidak dijawab: pesanan batal otomatis dan uang kembali ke pelanggan.',
                  style: gaya(12.5, FontWeight.w600, warna: CiisWarna.teksKedua),
                ),
              )
            : null,
      ),
      bottomNavigationBar: perluJawab
          ? DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: CiisWarna.garis)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 16),
                  child: Row(
                    children: [
                      OutlinedButton(
                        onPressed: _memproses ? null : _tolak,
                        style: OutlinedButton.styleFrom(minimumSize: const Size(92, 56)),
                        child: const Text('Tolak'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: _memproses
                              ? null
                              : () => _jalankan(() => ref.read(repoMitraProvider).setujui(widget.kode), 'Pesanan disetujui dan terjadwal.'),
                          child: const Text('Setujui pesanan'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

/// Lembar Tolak pesanan ini? (M031)
class _LembarTolak extends StatefulWidget {
  const _LembarTolak({required this.alasan, required this.namaPelanggan});
  final List<String> alasan;
  final String namaPelanggan;
  @override
  State<_LembarTolak> createState() => _LembarTolakState();
}

class _LembarTolakState extends State<_LembarTolak> {
  String? _pilih;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KepalaLembar('Tolak pesanan ini?'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RadioGroup<String>(
                groupValue: _pilih,
                onChanged: (v) => setState(() => _pilih = v),
                child: Column(
                  children: [
                    for (final a in widget.alasan)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(CiisSudut.isian),
                            side: BorderSide(color: _pilih == a ? CiisWarna.tinta : CiisWarna.garis, width: _pilih == a ? 2 : 1),
                          ),
                          child: RadioListTile<String>(
                            value: a,
                            controlAffinity: ListTileControlAffinity.trailing,
                            activeColor: CiisWarna.tinta,
                            title: Text(a, style: gaya(15, FontWeight.w800)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.isian)),
                child: Row(
                  children: [
                    const Icon(Ikon.peringatanGaris, size: 16, color: CiisWarna.teksKedua),
                    const SizedBox(width: 8),
                    Text('Uang ${widget.namaPelanggan} akan kembali penuh.', style: gaya(13, FontWeight.w600, warna: CiisWarna.teksKedua)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _pilih == null ? null : () => Navigator.pop(context, _pilih), child: const Text('Tolak pesanan')),
              const SizedBox(height: CiisJarak.md),
            ],
          ),
        ),
      ],
    ),
  );
}
