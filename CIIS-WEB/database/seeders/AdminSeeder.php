<?php

namespace Database\Seeders;

use App\Models\Admin;
use App\Models\Permission;
use App\Models\Role;
use Illuminate\Database\Seeder;

// Peran dan hak akses sesuai tabel ALUR 5.6. Admin pertama dibuat langsung (super admin), admin lain lewat undangan.
class AdminSeeder extends Seeder
{
    public function run(): void
    {
        $hak = [
            'verifikasi' => ['Verifikasi fotografer', ['super_admin', 'admin_verifikasi']],
            'keluhan' => ['Keluhan dan refund', ['super_admin', 'admin_keluhan']],
            'batal_darurat' => ['Batal darurat', ['super_admin', 'admin_keluhan']],
            'katalog' => ['Kategori dan kota', ['super_admin', 'admin_verifikasi']],
            'bekukan' => ['Bekukan pengguna', ['super_admin', 'admin_keluhan']],
            'rekap' => ['Rekap dan download data', ['super_admin']],
            'isi' => ['Pengumuman dan isi', ['super_admin']],
            'admin' => ['Admin dan pengaturan', ['super_admin']],
        ];
        $peran = [];
        foreach (['super_admin' => 'Super admin', 'admin_verifikasi' => 'Admin verifikasi', 'admin_keluhan' => 'Admin keluhan'] as $nama => $label) {
            $peran[$nama] = Role::create(['name' => $nama, 'label' => $label]);
        }
        foreach ($hak as $nama => [$label, $untuk]) {
            $izin = Permission::create(['name' => $nama, 'label' => $label]);
            foreach ($untuk as $p) {
                $peran[$p]->permissions()->attach($izin);
            }
        }

        // Hanya untuk lingkungan lokal. Google Authenticator dipasang saat pertama masuk.
        Admin::create([
            'name' => 'Mada Akhmad Zulfi Hizaghi',
            'email' => 'mada@contoh.test',
            'password' => env('ADMIN_PASSWORD_LOKAL', 'ganti-password-lokal'),
            'role_id' => $peran['super_admin']->id,
        ]);
    }
}
