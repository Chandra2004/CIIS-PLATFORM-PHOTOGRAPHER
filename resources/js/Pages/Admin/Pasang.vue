<script setup>
import { Head, useForm } from '@inertiajs/vue3';
import { ref } from 'vue';
import KotakKode from '@/Components/KotakKode.vue';
import LayoutMasuk from '@/Layouts/LayoutMasuk.vue';

// Layar A085: verifikasi 2 langkah wajib untuk semua admin. Kode QR asli dari server.
const props = defineProps({ qr_svg: String, rahasia: String });
const form = useForm({ kode: '' });
const lihatRahasia = ref(false);
// Kode lengkap langsung terkirim; kiriman kedua diabaikan selama yang pertama diproses.
const kirim = () => {
    if (form.processing) return;
    form.post('/admin/pasang-verifikasi', { onError: () => form.reset('kode') });
};
</script>

<template>
    <Head title="Verifikasi 2 langkah" />
    <LayoutMasuk>
        <h1 class="mt-7 font-judul text-[26px] font-extrabold">Verifikasi 2 langkah</h1>
        <p class="mt-1 text-[14px] leading-relaxed font-semibold text-asap">Pindai kode ini dengan Google Authenticator, lalu masukkan kode yang muncul.</p>
        <div class="mx-auto mt-6 w-fit rounded-[16px] bg-white p-3 ring-1 ring-garis" v-html="props.qr_svg"></div>
        <button type="button" class="mt-3 w-full text-center text-[12.5px] font-bold text-asap underline underline-offset-2" @click="lihatRahasia = !lihatRahasia">
            Tidak bisa memindai? Ketik kodenya
        </button>
        <p v-if="lihatRahasia" class="angka mt-2 rounded-[10px] bg-halaman p-2.5 text-center text-[13px] font-black tracking-wider break-all">{{ props.rahasia }}</p>
        <form @submit.prevent="kirim">
            <KotakKode v-model="form.kode" :salah="!!form.errors.kode" @lengkap="kirim" />
            <p v-if="form.errors.kode" class="mt-3 text-center text-[13px] font-semibold text-merah">{{ form.errors.kode }}</p>
            <button type="submit" :disabled="form.processing || form.kode.length < 6" class="mt-7 grid h-12 w-full place-items-center rounded-[12px] bg-tinta text-[15px] font-extrabold text-white disabled:bg-redup disabled:text-asap">
                {{ form.processing ? 'Memeriksa...' : 'Aktifkan' }}
            </button>
        </form>
    </LayoutMasuk>
</template>
