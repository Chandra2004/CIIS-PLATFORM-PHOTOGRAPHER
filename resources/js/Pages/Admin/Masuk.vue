<script setup>
import { Head, useForm } from '@inertiajs/vue3';
import { PhEnvelopeSimple, PhEye, PhEyeSlash, PhLockSimple, PhWarningCircle } from '@phosphor-icons/vue';
import { ref } from 'vue';
import LayoutMasuk from '@/Layouts/LayoutMasuk.vue';

// Layar A001 dan A003. Akun admin hanya dibuat lewat undangan, jadi tidak ada tombol daftar.
defineProps({ pesan: String });
const form = useForm({ email: '', password: '' });
const lihat = ref(false);
const kirim = () => form.post('/admin/masuk', { onFinish: () => form.reset('password') });
</script>

<template>
    <Head title="Masuk" />
    <LayoutMasuk>
        <h1 class="mt-7 font-judul text-[26px] font-extrabold">Masuk</h1>
        <p class="mt-1 text-[14px] font-semibold text-asap">Masuk dengan akun admin.</p>
        <p v-if="pesan" class="mt-5 rounded-[12px] bg-kuning-muda p-3.5 text-[13px] font-semibold">{{ pesan }}</p>
        <p v-if="form.errors.email" class="mt-5 flex items-start gap-2.5 rounded-[12px] bg-merah-muda p-3.5 text-[13px] font-semibold text-merah">
            <PhWarningCircle :size="17" weight="fill" class="mt-0.5 shrink-0" />{{ form.errors.email }}
        </p>
        <form class="mt-5" @submit.prevent="kirim">
            <label class="text-[13px] font-extrabold" for="email">Email</label>
            <div class="mt-1.5 flex h-12 items-center gap-2 rounded-[12px] px-4 ring-1 ring-garis focus-within:ring-2 focus-within:ring-tinta">
                <PhEnvelopeSimple :size="18" class="text-asap" />
                <input id="email" v-model="form.email" type="email" autocomplete="username" class="w-full bg-transparent text-[15px] font-semibold outline-none" />
            </div>
            <label class="mt-4 block text-[13px] font-extrabold" for="password">Password</label>
            <div class="mt-1.5 flex h-12 items-center gap-2 rounded-[12px] px-4 ring-1 ring-garis focus-within:ring-2 focus-within:ring-tinta">
                <PhLockSimple :size="18" class="text-asap" />
                <input id="password" v-model="form.password" :type="lihat ? 'text' : 'password'" autocomplete="current-password" class="w-full bg-transparent text-[15px] font-semibold outline-none" />
                <button type="button" class="text-asap" :aria-label="lihat ? 'Sembunyikan password' : 'Lihat password'" @click="lihat = !lihat">
                    <component :is="lihat ? PhEyeSlash : PhEye" :size="18" />
                </button>
            </div>
            <p v-if="form.errors.password" class="mt-1.5 text-[12.5px] font-semibold text-merah">{{ form.errors.password }}</p>
            <button type="submit" :disabled="form.processing" class="mt-7 grid h-12 w-full place-items-center rounded-[12px] bg-tinta text-[15px] font-extrabold text-white disabled:bg-redup disabled:text-asap">
                {{ form.processing ? 'Memeriksa...' : 'Masuk' }}
            </button>
        </form>
        <p class="mt-5 text-center text-[13px] font-semibold text-asap">Akun dibuat oleh tim Ciis.</p>
    </LayoutMasuk>
</template>
