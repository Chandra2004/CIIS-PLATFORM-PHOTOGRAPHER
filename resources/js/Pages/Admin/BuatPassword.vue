<script setup>
import { Head, useForm } from '@inertiajs/vue3';
import { PhEye, PhEyeSlash } from '@phosphor-icons/vue';
import { computed, ref } from 'vue';
import LayoutMasuk from '@/Layouts/LayoutMasuk.vue';

// Layar A084: password admin minimal 12 karakter, gabungan huruf, angka, dan simbol.
const props = defineProps({ token: String });
const form = useForm({ password: '', password_confirmation: '' });
const lihat = ref(false);
const kekuatan = computed(() => {
    const p = form.password;
    const syarat = [p.length >= 12, /[A-Za-z]/.test(p), /\d/.test(p), /[^A-Za-z0-9]/.test(p)].filter(Boolean).length;
    if (!p) return null;
    return syarat === 4 ? ['Kuat', 'text-hijau'] : syarat >= 3 ? ['Hampir', 'text-kuning-tua'] : ['Lemah', 'text-merah'];
});
const kirim = () => form.post(`/admin/undangan/${props.token}/password`, { onFinish: () => form.reset('password_confirmation') });
</script>

<template>
    <Head title="Buat password" />
    <LayoutMasuk>
        <h1 class="mt-7 font-judul text-[26px] font-extrabold">Buat password</h1>
        <p class="mt-1 text-[14px] font-semibold text-asap">Minimal 12 karakter, gabungan huruf, angka, dan simbol.</p>
        <form class="mt-5" @submit.prevent="kirim">
            <label class="text-[13px] font-extrabold" for="password">Password</label>
            <div class="mt-1.5 flex h-12 items-center gap-2 rounded-[12px] px-4 ring-1 ring-garis focus-within:ring-2 focus-within:ring-tinta">
                <input id="password" v-model="form.password" :type="lihat ? 'text' : 'password'" autocomplete="new-password" class="w-full bg-transparent text-[15px] font-semibold outline-none" />
                <button type="button" :aria-label="lihat ? 'Sembunyikan password' : 'Lihat password'" @click="lihat = !lihat">
                    <component :is="lihat ? PhEyeSlash : PhEye" :size="18" class="text-asap" />
                </button>
            </div>
            <p v-if="kekuatan" class="mt-1.5 text-[12.5px] font-extrabold" :class="kekuatan[1]">{{ kekuatan[0] }}</p>
            <p v-if="form.errors.password" class="mt-1 text-[12.5px] font-bold text-merah">{{ form.errors.password }}</p>
            <label class="mt-4 block text-[13px] font-extrabold" for="ulang">Ulangi password</label>
            <div class="mt-1.5 flex h-12 items-center rounded-[12px] px-4 ring-1 ring-garis focus-within:ring-2 focus-within:ring-tinta">
                <input id="ulang" v-model="form.password_confirmation" :type="lihat ? 'text' : 'password'" autocomplete="new-password" class="w-full bg-transparent text-[15px] font-semibold outline-none" />
            </div>
            <button :disabled="form.processing" class="mt-6 h-12 w-full rounded-full bg-tinta text-[15px] font-extrabold text-white disabled:opacity-60">Lanjut</button>
        </form>
    </LayoutMasuk>
</template>
