<?php

namespace Database\Seeders;

use App\Models\Setting;
use Illuminate\Database\Seeder;

// Angka aturan bisnis yang bisa diubah admin (RULES bagian 1 sampai 6, ALUR 6.4).
class PengaturanSeeder extends Seeder
{
    public function run(): void
    {
        $nilai = [
            'otp_digit' => 6, 'otp_berlaku_menit' => 10, 'otp_kirim_ulang_detik' => 60, 'otp_maks_per_jam' => 5, 'otp_salah_maks' => 5, 'kunci_akun_menit' => 15,
            'token_berlaku_hari' => 90, 'web_mitra_tidak_aktif_hari' => 7, 'qr_web_berlaku_detik' => 60, 'permintaan_web_berlaku_menit' => 2,
            'batas_bayar_menit' => 15, 'maks_menunggu_bayar' => 2, 'konfirmasi_manual_jam' => 2, 'jeda_sesi_menit' => 60, 'maks_lama_sesi_jam' => 8,
            'min_foto_edit_per_jam' => 15, 'pesan_paling_jauh_bulan' => 6, 'berangkat_mulai_jam_sebelum' => 3, 'radius_sampai_meter' => 300,
            'batas_foto_mentah_hari' => 2, 'batas_pilih_foto_hari' => 2, 'batas_hasil_edit_hari' => 7, 'waktu_cek_hari' => 3, 'maks_hasil_edit_mb' => 20,
            'simpan_resolusi_penuh_hari' => 30, 'simpan_resolusi_penuh_pro_hari' => 365, 'simpan_kompres_bulan' => 6,
            'biaya_transfer' => 5000, 'teguran_berlaku_bulan' => 3, 'teguran_maks' => 3, 'hapus_akun_tunggu_hari' => 30,
            'pro_bulanan' => 79000, 'pro_tahunan' => 790000, 'pro_perkenalan' => 49000, 'pro_perkenalan_bulan' => 6,
        ];
        foreach ($nilai as $key => $value) {
            Setting::create(['key' => $key, 'value' => (string) $value]);
        }
    }
}
