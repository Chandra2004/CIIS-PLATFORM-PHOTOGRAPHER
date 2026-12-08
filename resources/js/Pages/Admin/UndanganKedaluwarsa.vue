<script setup>
import { Head, Link } from '@inertiajs/vue3';
import LayoutMasuk from '@/Layouts/LayoutMasuk.vue';

// Layar A087: undangan lewat 48 jam, sudah dipakai, atau link salah.
</script>

<template>
    <Head title="Undangan kedaluwarsa" />
    <LayoutMasuk>
        <h1 class="mt-7 font-judul text-[26px] font-extrabold">Undangan kedaluwarsa</h1>
        <p class="mt-1 text-[14px] font-semibold text-asap">Undangan berlaku 48 jam dan hanya bisa dipakai sekali. Minta super admin mengirim ulang undangan.</p>
        <Link href="/admin/masuk" class="mt-6 flex h-12 items-center justify-center rounded-full bg-tinta text-[15px] font-extrabold text-white">Ke halaman masuk</Link>
    </LayoutMasuk>
</template>
