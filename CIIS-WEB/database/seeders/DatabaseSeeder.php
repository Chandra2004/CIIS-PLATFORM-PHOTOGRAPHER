<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $this->call([KatalogSeeder::class, AdminSeeder::class, PengaturanSeeder::class, PenggunaContohSeeder::class]);
    }
}
