import 'package:material_ui/material_ui.dart';

import 'ikon.dart';

import '../app/tema.dart';

/// Tombol utama menempel di bawah layar formulir (DESIGN.md: satu tombol utama per layar).
class BilahBawah extends StatelessWidget {
  const BilahBawah({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      decoration: const BoxDecoration(
        color: CiisWarna.latar,
        border: Border(top: BorderSide(color: CiisWarna.garis)),
      ),
      padding: const EdgeInsets.fromLTRB(CiisJarak.tepiLayar, 16, CiisJarak.tepiLayar, 16),
      child: child,
    ),
  );
}

/// Tombol utama dengan keadaan memproses: tombol terkunci dan menampilkan putaran kecil.
class TombolUtama extends StatelessWidget {
  const TombolUtama({super.key, required this.label, this.onPressed, this.memproses = false, this.ikon});
  final String label;
  final VoidCallback? onPressed;
  final bool memproses;
  final IconData? ikon;

  @override
  Widget build(BuildContext context) {
    final warnaTeks = Theme.of(context).colorScheme.onPrimary;
    return FilledButton(
      onPressed: memproses ? null : onPressed,
      child: memproses
          ? SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: onPressed == null ? CiisWarna.teksKedua : warnaTeks),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ikon != null) ...[Icon(ikon, size: 20), const SizedBox(width: CiisJarak.sm)],
                Text(label),
              ],
            ),
    );
  }
}

/// Tautan teks bergaris bawah, misalnya "Kirim lewat SMS".
class TautanTeks extends StatelessWidget {
  const TautanTeks(this.label, {super.key, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    child: Text(
      label,
      style: TextStyle(
        decoration: onPressed == null ? null : TextDecoration.underline,
        color: onPressed == null ? CiisWarna.teksKedua : null,
      ),
    ),
  );
}

/// Kotak info abu dengan ikon (misalnya peringatan jangan bagikan kode).
class KotakInfo extends StatelessWidget {
  const KotakInfo(this.teks, {super.key, this.ikon = Ikon.info});
  final String teks;
  final IconData ikon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: CiisWarna.permukaanHalus, borderRadius: BorderRadius.circular(CiisSudut.isian)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(ikon, size: 18, color: CiisWarna.teksUtama),
        const SizedBox(width: 8),
        Expanded(child: Text(teks, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13))),
      ],
    ),
  );
}

/// Ubah sisa detik menjadi mm:dd, misalnya 00:42.
String formatMenitDetik(int detik) {
  final d = detik < 0 ? 0 : detik;
  return '${(d ~/ 60).toString().padLeft(2, '0')}:${(d % 60).toString().padLeft(2, '0')}';
}
