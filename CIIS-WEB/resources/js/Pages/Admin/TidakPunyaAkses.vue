<script setup>
import { Head, Link } from '@inertiajs/vue3';

// Layar A045: halaman di luar hak akses peran.
defineProps({ peran: String });
</script>

<template>
    <Head title="Tidak punya akses" />
    <div class="flex min-h-screen flex-col items-center justify-center bg-white p-6 text-center">
        <div class="flex items-center gap-2">
            <img src="/img/ciis-logo.png" alt="ciis" class="h-6 w-auto" />
            <span class="rounded-[6px] bg-redup px-1.5 py-0.5 text-[11px] font-extrabold text-asap">admin</span>
        </div>
        <p class="mt-8 font-judul text-[96px] leading-none font-extrabold text-redup">403</p>
        <h1 class="mt-4 font-judul text-[26px] font-extrabold">Tidak punya akses</h1>
        <p class="mt-2 max-w-[420px] text-[15px] font-semibold text-asap">
            Peranmu{{ peran ? ` sebagai ${peran}` : '' }} tidak bisa membuka halaman ini. Minta super admin kalau perlu akses.
        </p>
        <Link href="/admin" class="mt-6 rounded-full bg-tinta px-6 py-3 text-[14px] font-extrabold text-white">Kembali ke beranda</Link>
    </div>
</template>
