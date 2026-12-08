import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../core/galat.dart';
import '../../ui/komponen.dart';
import 'repo_auth.dart';
import 'sesi.dart';

/// Langkah wajib untuk akun baru: nama dan email, tanpa tombol Lewati (ALUR 2.2 langkah 4, layar C013 dan C182).
class LayarLengkapiProfil extends ConsumerStatefulWidget {
  const LayarLengkapiProfil({super.key});

  @override
  ConsumerState<LayarLengkapiProfil> createState() => _LayarLengkapiProfilState();
}

class _LayarLengkapiProfilState extends ConsumerState<LayarLengkapiProfil> {
  final _nama = TextEditingController();
  final _email = TextEditingController();
  String? _salahNama;
  String? _salahEmail;
  bool _memproses = false;

  static final _polaEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

  bool get _bisaLanjut => _nama.text.trim().length >= 2 && _polaEmail.hasMatch(_email.text.trim());

  @override
  void initState() {
    super.initState();
    // Pesan salah hilang begitu pengguna mengetik lagi.
    _nama.addListener(() => setState(() => _salahNama = null));
    _email.addListener(() => setState(() => _salahEmail = null));
  }

  @override
  void dispose() {
    _nama.dispose();
    _email.dispose();
    super.dispose();
  }

  void _cekEmail() {
    final e = _email.text.trim();
    setState(() => _salahEmail = e.isNotEmpty && !_polaEmail.hasMatch(e) ? 'Format email belum benar' : null);
  }

  Future<void> _lanjut() async {
    setState(() {
      _memproses = true;
      _salahNama = null;
      _salahEmail = null;
    });
    try {
      final p = await ref.read(repoAuthProvider).lengkapiProfil(_nama.text.trim(), _email.text.trim());
      ref.read(sesiProvider.notifier).masuk(p);
    } on GalatApi catch (g) {
      if (!mounted) return;
      setState(() {
        _salahNama = g.kolom('name');
        _salahEmail = g.kolom('email');
      });
      if (_salahNama == null && _salahEmail == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(g.pesan)));
      }
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teks = Theme.of(context).textTheme;
    // Tidak bisa dilewati: tombol kembali Android tidak menutup layar ini.
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Lengkapi profil'),
              Text('Langkah terakhir', style: teks.bodySmall),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: CiisJarak.tepiLayar),
          children: [
            const SizedBox(height: CiisJarak.sm),
            Text(
              'Kenalan dulu. Email dipakai untuk invoice dan memulihkan akun kalau nomor HP hilang.',
              style: teks.bodyMedium?.copyWith(color: CiisWarna.teksKedua),
            ),
            const SizedBox(height: CiisJarak.lg),
            Text('Nama lengkap', style: teks.labelLarge),
            const SizedBox(height: CiisJarak.sm),
            TextField(
              controller: _nama,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(hintText: 'Nama sesuai KTP', errorText: _salahNama),
            ),
            const SizedBox(height: CiisJarak.md),
            Text('Email', style: teks.labelLarge),
            const SizedBox(height: CiisJarak.sm),
            Focus(
              onFocusChange: (fokus) => fokus ? null : _cekEmail(),
              child: TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(hintText: 'nama@email.com', errorText: _salahEmail),
                onSubmitted: (_) => _bisaLanjut ? _lanjut() : _cekEmail(),
              ),
            ),
          ],
        ),
        bottomNavigationBar: BilahBawah(
          child: TombolUtama(label: 'Lanjut', memproses: _memproses, onPressed: _bisaLanjut ? _lanjut : null),
        ),
      ),
    );
  }
}
