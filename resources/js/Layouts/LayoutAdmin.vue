<script setup>
import { Link, router, usePage } from '@inertiajs/vue3';
import { PhHouse, PhList, PhPackage, PhSealCheck, PhSignOut, PhUserGear, PhX } from '@phosphor-icons/vue';
import { computed, ref, watch } from 'vue';

// Kerangka panel admin (layar A004): menu samping 248 px dan kepala 72 px.
// Responsif (DESIGN.md Admin): >= 1024 px menu penuh, 768-1023 px rail ikon 72 px, < 768 px menu laci dari tombol di kepala.
// Menu hanya berisi fitur yang sudah selesai; menu lain menyusul bersama fiturnya (RULES 7.4).
defineProps({ judul: String, sub: String });
const page = usePage();
const admin = computed(() => page.props.admin);
// Menu mengikuti hak akses peran (ALUR 5.6): menu yang bukan haknya tidak ditampilkan.
const hak = computed(() => admin.value?.hak ?? []);
const menu = computed(() => [
    { label: 'Beranda', href: '/admin', ikon: PhHouse, aktif: page.url === '/admin' },
    hak.value.includes('verifikasi') && { label: 'Verifikasi', href: '/admin/verifikasi', ikon: PhSealCheck, aktif: page.url.startsWith('/admin/verifikasi'), angka: page.props.antrean?.verifikasi },
    hak.value.includes('verifikasi') && { label: 'Periksa paket', href: '/admin/paket', ikon: PhPackage, aktif: page.url.startsWith('/admin/paket'), angka: page.props.antrean?.paket },
    hak.value.includes('admin') && { label: 'Admin dan peran', href: '/admin/admin', ikon: PhUserGear, aktif: page.url.startsWith('/admin/admin') },
].filter(Boolean));
const keluar = () => router.post('/admin/keluar');
const laci = ref(false);
watch(() => page.url, () => (laci.value = false));
</script>

<template>
    <div class="flex min-h-screen bg-halaman" @keydown.esc="laci = false">
        <!-- Rail ikon (768-1023 px) dan menu penuh (>= 1024 px) -->
        <aside class="sticky top-0 hidden h-screen w-[72px] shrink-0 flex-col items-center border-r border-garis bg-white py-6 md:flex lg:w-[248px] lg:items-stretch lg:px-4">
            <div class="flex items-center gap-2 lg:px-3">
                <img src="/img/ciis-logo.png" alt="ciis" class="h-6 w-auto" />
                <span class="hidden rounded-[6px] bg-redup px-1.5 py-0.5 text-[11px] font-extrabold text-asap lg:inline">admin</span>
            </div>
            <nav class="mt-8 space-y-1">
                <Link
                    v-for="m in menu"
                    :key="m.label"
                    :href="m.href"
                    :title="m.label"
                    :aria-label="m.label"
                    class="relative flex h-12 w-12 items-center justify-center gap-3 rounded-[12px] text-[14px] lg:h-auto lg:w-auto lg:justify-start lg:px-3 lg:py-3"
                    :class="m.aktif ? 'bg-halaman font-extrabold text-tinta' : 'font-semibold text-asap hover:bg-halaman'"
                >
                    <component :is="m.ikon" :size="20" :weight="m.aktif ? 'fill' : 'regular'" />
                    <span class="hidden lg:inline">{{ m.label }}</span>
                    <span v-if="m.angka" class="absolute top-1 right-1 rounded-full bg-kuning px-1.5 text-[11px] font-black lg:static lg:ml-auto lg:px-2">{{ m.angka }}</span>
                </Link>
            </nav>
            <div class="mt-auto hidden rounded-[16px] bg-halaman p-4 lg:block">
                <p class="text-[12px] font-bold text-asap">Masuk sebagai</p>
                <div class="mt-2 flex items-center gap-2">
                    <span class="grid h-8 w-8 place-items-center rounded-full bg-kuning text-[13px] font-black">{{ admin?.initial }}</span>
                    <div class="min-w-0">
                        <p class="text-[13.5px] leading-tight font-extrabold">{{ admin?.name }}</p>
                        <p class="text-[12px] font-semibold text-asap">{{ admin?.role }}</p>
                    </div>
                </div>
            </div>
            <span class="mt-auto grid h-10 w-10 place-items-center rounded-full bg-kuning text-[13px] font-black lg:hidden" :title="admin?.name">{{ admin?.initial }}</span>
        </aside>

        <!-- Menu laci (< 768 px) -->
        <Transition enter-from-class="opacity-0" leave-to-class="opacity-0" enter-active-class="transition-opacity duration-200 ease-out" leave-active-class="transition-opacity duration-150 ease-in">
            <div v-if="laci" class="fixed inset-0 z-40 bg-tinta/45 md:hidden" @click="laci = false" />
        </Transition>
        <Transition enter-from-class="-translate-x-full" leave-to-class="-translate-x-full" enter-active-class="transition-transform duration-300 ease-out" leave-active-class="transition-transform duration-200 ease-in">
            <aside v-if="laci" class="fixed inset-y-0 left-0 z-50 flex w-[280px] flex-col bg-white px-4 py-6 md:hidden" aria-label="Menu admin">
                <div class="flex items-center gap-2 px-3">
                    <img src="/img/ciis-logo.png" alt="ciis" class="h-6 w-auto" />
                    <span class="rounded-[6px] bg-redup px-1.5 py-0.5 text-[11px] font-extrabold text-asap">admin</span>
                    <button type="button" class="ml-auto grid h-12 w-12 place-items-center rounded-full hover:bg-halaman" aria-label="Tutup menu" @click="laci = false"><PhX :size="20" /></button>
                </div>
                <nav class="mt-8 space-y-1">
                    <Link
                        v-for="m in menu"
                        :key="m.label"
                        :href="m.href"
                        class="flex items-center gap-3 rounded-[12px] px-3 py-3 text-[14px]"
                        :class="m.aktif ? 'bg-halaman font-extrabold text-tinta' : 'font-semibold text-asap hover:bg-halaman'"
                    >
                        <component :is="m.ikon" :size="20" :weight="m.aktif ? 'fill' : 'regular'" />
                        {{ m.label }}
                        <span v-if="m.angka" class="ml-auto rounded-full bg-kuning px-2 text-[11px] font-black">{{ m.angka }}</span>
                    </Link>
                </nav>
            </aside>
        </Transition>

        <div class="flex min-w-0 flex-1 flex-col">
            <header class="flex h-[72px] shrink-0 items-center gap-4 border-b border-garis bg-white px-4 md:px-6 lg:px-8">
                <button type="button" class="-ml-2 grid h-12 w-12 shrink-0 place-items-center rounded-full hover:bg-halaman md:hidden" aria-label="Buka menu" @click="laci = true">
                    <PhList :size="22" />
                </button>
                <div class="min-w-0 flex-1">
                    <h1 class="truncate font-judul text-[20px] leading-tight font-extrabold">{{ judul }}</h1>
                    <p v-if="sub" class="mt-0.5 truncate text-[13px] font-semibold text-asap">{{ sub }}</p>
                </div>
                <button type="button" class="flex h-12 items-center gap-2 rounded-[12px] px-4 text-[13px] font-extrabold ring-1 ring-garis hover:bg-halaman" aria-label="Keluar" @click="keluar">
                    <PhSignOut :size="16" /> <span class="hidden sm:inline">Keluar</span>
                </button>
            </header>
            <div class="mx-auto w-full max-w-[1280px]">
                <div v-if="page.props.flash?.pesan" class="mx-4 mt-6 rounded-[12px] bg-hijau-muda px-4 py-3 text-[13.5px] font-bold text-hijau md:mx-6 lg:mx-8">{{ page.props.flash.pesan }}</div>
                <main class="p-4 md:p-6 lg:p-8"><slot /></main>
            </div>
        </div>
    </div>
</template>
