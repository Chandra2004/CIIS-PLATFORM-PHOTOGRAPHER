import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app/tema.dart';

/// 6 kotak kode OTP. Satu kolom teks tersembunyi menerima ketikan dan tempelan,
/// jadi kode yang terisi otomatis dari keyboard juga langsung masuk.
class KotakOtp extends StatefulWidget {
  const KotakOtp({super.key, required this.pengendali, required this.saatLengkap, this.salah = false, this.aktif = true});
  final TextEditingController pengendali;
  final ValueChanged<String> saatLengkap;
  final bool salah;
  final bool aktif;

  @override
  State<KotakOtp> createState() => _KotakOtpState();
}

class _KotakOtpState extends State<KotakOtp> {
  final _fokus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.pengendali.addListener(_ubah);
    WidgetsBinding.instance.addPostFrameCallback((_) => _fokus.requestFocus());
  }

  void _ubah() {
    setState(() {});
    if (widget.pengendali.text.length == 6) widget.saatLengkap(widget.pengendali.text);
  }

  @override
  void didUpdateWidget(KotakOtp lama) {
    super.didUpdateWidget(lama);
    // Setelah server selesai memeriksa (misalnya kode salah), kursor siap lagi tanpa harus disentuh.
    if (!lama.aktif && widget.aktif) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fokus.requestFocus());
    }
  }

  @override
  void dispose() {
    widget.pengendali.removeListener(_ubah);
    _fokus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teks = widget.pengendali.text;
    return GestureDetector(
      onTap: () => _fokus.requestFocus(),
      child: Stack(
        children: [
          Opacity(
            opacity: 0,
            child: TextField(
              controller: widget.pengendali,
              focusNode: _fokus,
              enabled: widget.aktif,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(6, (i) {
              final terisi = i < teks.length;
              final kursor = i == teks.length && _fokus.hasFocus && widget.aktif;
              final garis = widget.salah ? CiisWarna.merah : (kursor ? CiisWarna.tinta : CiisWarna.garis);
              return AnimatedContainer(
                duration: CiisGerak.tekan,
                width: 50,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: CiisWarna.latar,
                  borderRadius: BorderRadius.circular(CiisSudut.isian),
                  border: Border.all(color: garis, width: widget.salah || kursor ? 2 : 1),
                ),
                child: Text(terisi ? teks[i] : '', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontFamily: 'Geist')),
              );
            }),
          ),
        ],
      ),
    );
  }
}
