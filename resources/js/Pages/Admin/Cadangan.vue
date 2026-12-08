<script setup>
import { Head, router } from '@inertiajs/vue3';
import { PhCopy } from '@phosphor-icons/vue';
import { ref } from 'vue';
import LayoutMasuk from '@/Layouts/LayoutMasuk.vue';

// Layar A086: 10 kode cadangan sekali pakai, hanya tampil sekali.
const props = defineProps({ kode: Array });
const tersalin = ref(false);
const salin = async () => {
    await navigator.clipboard.writeText(props.kode.join('\n'));
    tersalin.value = true;
};
const lanjut = () => router.post('/admin/kode-cadangan');
</script>

<template>
    <Head title="Kode cadangan" />
    <LayoutMasuk>
        <h1 class="mt-7 font-judul text-[26px] font-extrabold">Kode cadangan</h1>
        <p class="mt-1 text-[14px] leading-relaxed font-semibold text-asap">Simpan di tempat aman. Setiap kode hanya bisa dipakai sekali saat HP tidak ada.</p>
        <div class="mt-6 grid grid-cols-2 gap-2">
            <span v-for="k in props.kode" :key="k" class="angka rounded-[10px] bg-halaman py-2.5 text-center text-[13.5px] font-black tracking-wider">{{ k }}</span>
        </div>
        <button type="button" class="mt-4 inline-flex items-center gap-1.5 rounded-[10px] px-4 py-2.5 text-[13px] font-extrabold ring-1 ring-garis" @click="salin">
            <PhCopy :size="15" /> {{ tersalin ? 'Tersalin' : 'Salin' }}
        </button>
        <button type="button" class="mt-6 grid h-12 w-full place-items-center rounded-[12px] bg-tinta text-[15px] font-extrabold text-white" @click="lanjut">Saya sudah menyimpannya</button>
    </LayoutMasuk>
</template>
