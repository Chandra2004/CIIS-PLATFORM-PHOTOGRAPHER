import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../ui/ikon.dart';

/// Foto KTP dengan bingkai kartu (layar M012). Mengembalikan path file, atau null kalau ditutup.
class LayarFotoKtp extends StatefulWidget {
  const LayarFotoKtp({super.key});

  @override
  State<LayarFotoKtp> createState() => _LayarFotoKtpState();
}

class _LayarFotoKtpState extends State<LayarFotoKtp> {
  CameraController? _kamera;
  XFile? _hasil;
  String? _galat;

  @override
  void initState() {
    super.initState();
    _buka();
  }

  Future<void> _buka() async {
    try {
      final semua = await availableCameras();
      final belakang = semua.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => semua.first);
      final k = CameraController(belakang, ResolutionPreset.high, enableAudio: false);
      await k.initialize();
      if (mounted) setState(() => _kamera = k);
    } catch (_) {
      if (mounted) setState(() => _galat = 'Kamera tidak bisa dibuka. Izinkan akses kamera di Setelan.');
    }
  }

  @override
  void dispose() {
    _kamera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teks = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(CiisJarak.md),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'Tutup',
                  ),
                  Expanded(
                    child: Text(
                      'Foto KTP',
                      textAlign: TextAlign.center,
                      style: teks.titleMedium?.copyWith(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(CiisSudut.kartu),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_hasil != null)
                        Image.file(File(_hasil!.path), fit: BoxFit.cover)
                      else if (_kamera != null)
                        FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: _kamera!.value.previewSize!.height,
                            height: _kamera!.value.previewSize!.width,
                            child: CameraPreview(_kamera!),
                          ),
                        )
                      else
                        Center(
                          child: Text(
                            _galat ?? 'Membuka kamera...',
                            style: const TextStyle(color: Colors.white),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      // Bingkai seukuran KTP (rasio 85,6 x 54 mm).
                      Center(
                        child: FractionallySizedBox(
                          widthFactor: 0.86,
                          child: AspectRatio(
                            aspectRatio: 85.6 / 54,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(color: CiisWarna.kuning, width: 3),
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(CiisJarak.xl, CiisJarak.md, CiisJarak.xl, 0),
              child: Text(
                'Taruh KTP di dalam bingkai. Pastikan tulisan terbaca dan tidak silau.',
                textAlign: TextAlign.center,
                style: teks.bodyMedium?.copyWith(color: Colors.white70),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(CiisJarak.lg),
              child: _hasil == null
                  ? GestureDetector(
                      onTap: _kamera == null
                          ? null
                          : () async {
                              final f = await _kamera!.takePicture();
                              setState(() => _hasil = f);
                            },
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        ),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                            ),
                            onPressed: () => setState(() => _hasil = null),
                            child: const Text('Foto ulang'),
                          ),
                        ),
                        const SizedBox(width: CiisJarak.sm),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: CiisWarna.kuning, foregroundColor: CiisWarna.tinta),
                            onPressed: () => Navigator.pop(context, _hasil!.path),
                            child: const Text('Pakai foto ini'),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _TahapWajah { cari, kedip, toleh, selesai, gagal }

/// Cek wajah hidup dengan Google ML Kit di HP (layar M196 sampai M199): kedipkan mata, lalu tolehkan ke kanan.
/// Setelah dua gerakan terdeteksi, selfie diambil otomatis. Mengembalikan path selfie, atau null.
class LayarCekWajah extends StatefulWidget {
  const LayarCekWajah({super.key});

  @override
  State<LayarCekWajah> createState() => _LayarCekWajahState();
}

class _LayarCekWajahState extends State<LayarCekWajah> {
  CameraController? _kamera;
  final _deteksi = FaceDetector(options: FaceDetectorOptions(enableClassification: true, performanceMode: FaceDetectorMode.fast));
  var _tahap = _TahapWajah.cari;
  bool _sibuk = false;
  bool _pernahTerbuka = false;
  DateTime _tanpaWajahSejak = DateTime.now();
  String? _selfie;

  @override
  void initState() {
    super.initState();
    _buka();
  }

  Future<void> _buka() async {
    try {
      final semua = await availableCameras();
      final depan = semua.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => semua.first);
      final k = CameraController(depan, ResolutionPreset.medium, enableAudio: false, imageFormatGroup: ImageFormatGroup.nv21);
      await k.initialize();
      if (!mounted) return;
      setState(() => _kamera = k);
      _tanpaWajahSejak = DateTime.now();
      await k.startImageStream((gambar) => _periksa(gambar, depan.sensorOrientation));
    } catch (_) {
      if (mounted) setState(() => _tahap = _TahapWajah.gagal);
    }
  }

  Future<void> _periksa(CameraImage gambar, int orientasi) async {
    if (_sibuk || _tahap == _TahapWajah.selesai || _tahap == _TahapWajah.gagal) return;
    _sibuk = true;
    try {
      final masukan = InputImage.fromBytes(
        bytes: gambar.planes.first.bytes,
        metadata: InputImageMetadata(
          size: Size(gambar.width.toDouble(), gambar.height.toDouble()),
          rotation: InputImageRotationValue.fromRawValue(orientasi) ?? InputImageRotation.rotation270deg,
          format: InputImageFormat.nv21,
          bytesPerRow: gambar.planes.first.bytesPerRow,
        ),
      );
      final wajah = await _deteksi.processImage(masukan);
      if (wajah.length != 1) {
        if (DateTime.now().difference(_tanpaWajahSejak).inSeconds > 8 && mounted) setState(() => _tahap = _TahapWajah.gagal);
        return;
      }
      _tanpaWajahSejak = DateTime.now();
      final w = wajah.first;
      final mataTerbuka = ((w.leftEyeOpenProbability ?? 1) + (w.rightEyeOpenProbability ?? 1)) / 2;
      switch (_tahap) {
        case _TahapWajah.cari:
          setState(() => _tahap = _TahapWajah.kedip);
        case _TahapWajah.kedip:
          if (mataTerbuka > 0.7) _pernahTerbuka = true;
          if (_pernahTerbuka && mataTerbuka < 0.2) setState(() => _tahap = _TahapWajah.toleh);
        case _TahapWajah.toleh:
          if ((w.headEulerAngleY ?? 0).abs() > 25) await _ambilSelfie();
        case _TahapWajah.selesai:
        case _TahapWajah.gagal:
          break;
      }
    } finally {
      _sibuk = false;
    }
  }

  Future<void> _ambilSelfie() async {
    final k = _kamera!;
    await k.stopImageStream();
    // Tunggu wajah kembali menghadap depan sebentar, lalu ambil foto.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final f = await k.takePicture();
    if (mounted) {
      setState(() {
        _selfie = f.path;
        _tahap = _TahapWajah.selesai;
      });
    }
  }

  Future<void> _ulangi() async {
    setState(() {
      _tahap = _TahapWajah.cari;
      _pernahTerbuka = false;
      _selfie = null;
    });
    await _kamera?.dispose();
    _kamera = null;
    await _buka();
  }

  @override
  void dispose() {
    _kamera?.dispose();
    _deteksi.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teks = Theme.of(context).textTheme;
    final (judul, sub, ikon, warnaLingkar) = switch (_tahap) {
      _TahapWajah.cari => ('Posisikan wajah', 'Wajah di dalam lingkaran, lepas masker dan kacamata hitam.', Icons.face, Colors.white),
      _TahapWajah.kedip => (
        'Kedipkan mata',
        'Wajah di dalam lingkaran, lepas masker dan kacamata hitam.',
        Icons.visibility_off_outlined,
        Colors.white,
      ),
      _TahapWajah.toleh => ('Tolehkan ke kanan', 'Pelan saja, lalu kembali menghadap depan.', Icons.turn_right, CiisWarna.kuning),
      _TahapWajah.selesai => (
        'Wajah terdeteksi',
        'Selfie tersimpan dan akan dicocokkan admin dengan KTP-mu.',
        Icons.check_circle,
        CiisWarna.hijau,
      ),
      _TahapWajah.gagal => (
        'Wajah belum terlihat',
        'Cari tempat lebih terang dan pastikan seluruh wajah ada di lingkaran.',
        Ikon.peringatan,
        CiisWarna.merah,
      ),
    };
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(CiisJarak.md),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'Tutup',
                  ),
                  Expanded(
                    child: Text(
                      'Cek wajah',
                      textAlign: TextAlign.center,
                      style: teks.titleMedium?.copyWith(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            const SizedBox(height: CiisJarak.xl),
            Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: warnaLingkar, width: 4),
              ),
              child: ClipOval(
                child: _selfie != null
                    ? Image.file(File(_selfie!), fit: BoxFit.cover)
                    : _kamera != null
                    ? FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: _kamera!.value.previewSize!.height,
                          height: _kamera!.value.previewSize!.width,
                          child: CameraPreview(_kamera!),
                        ),
                      )
                    : const SizedBox(),
              ),
            ),
            const SizedBox(height: CiisJarak.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(ikon, color: Colors.white, size: 26),
                const SizedBox(width: CiisJarak.sm),
                Text(judul, style: teks.titleLarge?.copyWith(color: Colors.white)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(CiisJarak.xl, CiisJarak.sm, CiisJarak.xl, 0),
              child: Text(
                sub,
                textAlign: TextAlign.center,
                style: teks.bodyMedium?.copyWith(color: Colors.white70),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
              child: switch (_tahap) {
                _TahapWajah.selesai => FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: CiisWarna.kuning, foregroundColor: CiisWarna.tinta),
                  onPressed: () => Navigator.pop(context, _selfie),
                  child: const Text('Lanjut'),
                ),
                _TahapWajah.gagal => FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: CiisWarna.tinta),
                  onPressed: _ulangi,
                  child: const Text('Coba lagi'),
                ),
                _ => const SizedBox(height: 56),
              },
            ),
            // Kamera emulator tidak menampilkan wajah sungguhan. Jalan pintas ini hanya ada di build debug, tidak pernah di rilis.
            if (kDebugMode && _tahap != _TahapWajah.selesai)
              TextButton(
                onPressed: _kamera == null
                    ? null
                    : () async {
                        if (_kamera!.value.isStreamingImages) await _kamera!.stopImageStream();
                        final f = await _kamera!.takePicture();
                        if (context.mounted) Navigator.pop(context, f.path);
                      },
                child: const Text('Lewati cek wajah (khusus build debug)', style: TextStyle(color: Colors.white54)),
              ),
            const SizedBox(height: CiisJarak.md),
            Text(
              'Diperiksa di HP. Selfie hanya dilihat admin Ciis untuk verifikasi.',
              style: teks.bodySmall?.copyWith(color: Colors.white38),
            ),
            const SizedBox(height: CiisJarak.md),
          ],
        ),
      ),
    );
  }
}
