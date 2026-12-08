<script setup>
import { Head, Link } from '@inertiajs/vue3';
import LayoutMasuk from '@/Layouts/LayoutMasuk.vue';

// Layar A083: link undangan dari email.
defineProps({ token: String, pengundang: String, peran: String, email: String, berlaku: String });
</script>

<template>
    <Head title="Undangan admin" />
    <LayoutMasuk>
        <h1 class="mt-7 font-judul text-[26px] font-extrabold">Kamu diundang</h1>
        <p class="mt-1 text-[14px] font-semibold text-asap">{{ pengundang }} mengundangmu sebagai <b class="text-tinta">{{ peran }}</b> di panel Ciis.</p>
        <div class="mt-5 space-y-2 rounded-[12px] bg-halaman p-4 text-[13.5px]">
            <div class="flex justify-between"><span class="font-semibold text-asap">Email</span><span class="font-extrabold">{{ email }}</span></div>
            <div class="flex justify-between"><span class="font-semibold text-asap">Berlaku sampai</span><span class="font-extrabold">{{ berlaku }}</span></div>
        </div>
        <Link :href="`/admin/undangan/${token}/password`" class="mt-6 flex h-12 items-center justify-center rounded-full bg-tinta text-[15px] font-extrabold text-white">Terima undangan</Link>
    </LayoutMasuk>
</template>
