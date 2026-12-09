<script setup>
import { Head, Link, useForm } from '@inertiajs/vue3';
import { ref } from 'vue';
import KotakKode from '@/Components/KotakKode.vue';
import LayoutMasuk from '@/Layouts/LayoutMasuk.vue';

// Layar A002, A040, A041: kode Google Authenticator, atau kode cadangan kalau HP tidak ada.
defineProps({ pesan: String });
const form = useForm({ kode: '' });
const cadangan = ref(false);
// Kode lengkap langsung terkirim; kiriman kedua diabaikan selama yang pertama diproses.
const kirim = () => {
    if (form.processing) return;
    form.post('/admin/kode', { onError: () => form.reset('kode') });
};
</script>

<template>
    <Head title="Kode verifikasi" />
    <LayoutMasuk>
        <h1 class="mt-7 font-judul text-[26px] font-extrabold">{{ cadangan ? 'Kode cadangan' : 'Kode verifikasi' }}</h1>
        <p class="mt-1 text-[14px] leading-relaxed font-semibold text-asap">
            <template v-if="cadangan">Masukkan salah satu kode cadangan yang kamu simpan. Setiap kode hanya bisa dipakai sekali.</template>
            <template v-else>Buka <b class="text-tinta">Google Authenticator</b> di HP-mu, lalu masukkan kode 6 digit untuk Ciis admin.</template>
        </p>
        <p v-if="pesan" class="mt-5 rounded-[12px] bg-kuning-muda p-3.5 text-[13px] font-semibold">{{ pesan }}</p>
        <form @submit.prevent="kirim">
            <KotakKode v-if="!cadangan" v-model="form.kode" :salah="!!form.errors.kode" @lengkap="kirim" />
            <input
                v-else
                v-model="form.kode"
                aria-label="Kode cadangan"
                placeholder="XXXX-XXXX"
                class="mt-7 h-12 w-full rounded-[12px] px-4 text-center text-[17px] font-black tracking-widest uppercase ring-1 ring-garis outline-none focus:ring-2 focus:ring-tinta"
            />
            <p v-if="form.errors.kode" class="mt-3 text-center text-[13px] font-semibold text-merah">{{ form.errors.kode }}</p>
            <button type="submit" :disabled="form.processing || form.kode.length < 6" class="mt-7 grid h-12 w-full place-items-center rounded-[12px] bg-tinta text-[15px] font-extrabold text-white disabled:bg-redup disabled:text-asap">
                {{ form.processing ? 'Memeriksa...' : 'Verifikasi' }}
            </button>
        </form>
        <button type="button" class="mt-5 w-full text-center text-[13px] font-extrabold underline underline-offset-2" @click="cadangan = !cadangan; form.reset(); form.clearErrors()">
            {{ cadangan ? 'Pakai Google Authenticator' : 'Pakai kode cadangan' }}
        </button>
        <Link href="/admin/masuk" class="mt-2 block text-center text-[13px] font-semibold text-asap">Kembali</Link>
    </LayoutMasuk>
</template>
