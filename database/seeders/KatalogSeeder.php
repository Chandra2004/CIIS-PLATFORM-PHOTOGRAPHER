<?php

namespace Database\Seeders;

use App\Models\Category;
use App\Models\City;
use App\Models\District;
use Illuminate\Database\Seeder;

// Kategori dan jenis foto sesuai ALUR 6.5, kota peluncuran Surabaya (PRD bagian 8).
class KatalogSeeder extends Seeder
{
    public function run(): void
    {
        // [kategori, ikon Phosphor, [jenis foto => [butuh flash, butuh cadangan]], [durasi minimal paket, kisaran harga wajar]]
        $katalog = [
            ['Wisuda', 'graduation-cap', ['Wisuda' => [false, false], 'Yudisium' => [false, false], 'Wisuda sekolah' => [false, false]], [1, 150000, 500000]],
            ['Prewedding & Pernikahan', 'heart', ['Prewedding' => [true, true], 'Lamaran' => [true, true], 'Pernikahan' => [true, true]], [2, 500000, 5000000]],
            ['Acara', 'confetti', ['Ulang tahun' => [true, false], 'Event dan dokumentasi' => [true, false]], [2, 400000, 2000000]],
            ['Keluarga & Potret', 'users-three', ['Keluarga' => [false, false], 'Potret personal' => [false, false], 'Maternity' => [false, false], 'Newborn' => [false, false], 'Hewan peliharaan' => [false, false]], [1, 200000, 1000000]],
            ['Produk & Komersial', 'package', ['Produk toko online' => [false, false], 'Makanan dan kuliner' => [false, false], 'Komersial dan brand' => [false, false]], [1, 250000, 1500000]],
            ['Liburan', 'airplane-tilt', ['Liburan' => [false, false]], [1, 250000, 1000000]],
        ];
        foreach ($katalog as $urut => [$nama, $ikon, $jenis, [$minJam, $bawah, $atas]]) {
            $kategori = Category::create(['name' => $nama, 'icon' => $ikon, 'sort' => $urut + 1,
                'min_duration_hours' => $minJam, 'price_low' => $bawah, 'price_high' => $atas]);
            foreach ($jenis as $namaJenis => [$flash, $cadangan]) {
                $kategori->photoTypes()->create(['name' => $namaJenis, 'requires_flash' => $flash, 'requires_backup' => $cadangan]);
            }
        }

        $surabaya = City::create(['name' => 'Surabaya', 'status' => 'aktif']);
        foreach (['Sidoarjo', 'Malang', 'Gresik'] as $kota) {
            City::create(['name' => $kota, 'status' => 'segera_hadir']);
        }
        $kecamatan = [
            ['Wonokromo', -7.2911, 112.7398], ['Gubeng', -7.2730, 112.7520], ['Tegalsari', -7.2690, 112.7380],
            ['Sukolilo', -7.2885, 112.7790], ['Rungkut', -7.3245, 112.7800], ['Genteng', -7.2580, 112.7420],
        ];
        foreach ($kecamatan as [$nama, $lat, $lng]) {
            District::create(['city_id' => $surabaya->id, 'name' => $nama, 'lat' => $lat, 'lng' => $lng]);
        }
    }
}
