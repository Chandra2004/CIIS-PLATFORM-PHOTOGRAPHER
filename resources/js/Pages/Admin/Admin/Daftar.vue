<script setup>
import { Head, Link, router, useForm } from '@inertiajs/vue3';
import { PhPlus, PhX } from '@phosphor-icons/vue';
import { computed, ref } from 'vue';
import LayoutAdmin from '@/Layouts/LayoutAdmin.vue';

// Layar A061 Daftar admin dan A062 Tambah admin. Admin baru masuk lewat undangan email (ALUR 5.6).
const props = defineProps({ daftar: Array, peran: Array, filter: String, jumlah: Number });
const tabs = computed(() => [
    { kunci: null, label: `Semua (${props.jumlah})` },
    { kunci: 'super_admin', label: 'Super admin' },
    { kunci: 'admin_verifikasi', label: 'Verifikasi' },
    { kunci: 'admin_keluhan', label: 'Keluhan' },
]);
const keterangan = {
    admin_verifikasi: 'Pengajuan fotografer dan kota',
    admin_keluhan: 'Keluhan, batal darurat, laporan',
    super_admin: 'Semua akses termasuk pengaturan',
};
const status = {
    aktif: ['Aktif', 'bg-hijau-muda text-hijau'],
    diundang: ['Menunggu', 'bg-kuning-muda'],
    kedaluwarsa: ['Undangan habis', 'bg-merah-muda text-merah'],
};
const buka = ref(false);
const urutPeran = [...props.peran].sort((a, b) => ['admin_verifikasi', 'admin_keluhan', 'super_admin'].indexOf(a.name) - ['admin_verifikasi', 'admin_keluhan', 'super_admin'].indexOf(b.name));
const form = useForm({ nama: '', email: '', peran_id: urutPeran[0]?.id });
const kirim = () => form.post('/admin/admin', { preserveScroll: true, onSuccess: () => { buka.value = false; form.reset(); } });
const atur = ref(null);
const ubahPeran = (a, peranId) => router.put(`/admin/admin/${a.id}/peran`, { peran_id: peranId }, { preserveScroll: true, onFinish: () => (atur.value = null) });
const undangUlang = (a) => router.post(`/admin/admin/${a.id}/undang-ulang`, {}, { preserveScroll: true, onFinish: () => (atur.value = null) });
</script>

<template>
    <Head title="Admin dan peran" />
    <LayoutAdmin judul="Admin dan peran" sub="Hanya super admin yang bisa menambah atau mengubah admin">
        <div class="mb-5 flex flex-wrap items-center gap-x-2 gap-y-3">
            <Link
                v-for="t in tabs"
                :key="t.label"
                :href="t.kunci ? `/admin/admin?peran=${t.kunci}` : '/admin/admin'"
                class="shrink-0 rounded-full px-4 py-2 text-[13px] whitespace-nowrap"
                :class="filter === t.kunci || (!filter && !t.kunci) ? 'bg-tinta font-extrabold text-white' : 'bg-white font-bold ring-1 ring-garis'"
            >{{ t.label }}</Link>
            <button class="ml-auto flex items-center gap-1.5 rounded-[10px] bg-tinta px-4 py-2.5 text-[13px] font-extrabold text-white" @click="buka = true">
                <PhPlus :size="15" weight="bold" /> Tambah admin
            </button>
        </div>
        <section class="rounded-[16px] bg-white p-5 ring-1 ring-garis">
            <div class="overflow-x-auto"><table class="w-full min-w-[640px]">
                <thead>
                    <tr class="text-left text-[12px] font-bold text-asap">
                        <th class="border-b border-garis pb-2.5">Admin</th><th class="border-b border-garis pb-2.5">Peran</th>
                        <th class="border-b border-garis pb-2.5">Terakhir aktif</th><th class="border-b border-garis pb-2.5">2 langkah</th>
                        <th class="border-b border-garis pb-2.5"></th>
                    </tr>
                </thead>
                <tbody>
                    <tr v-for="a in daftar" :key="a.id" class="text-[13.5px] font-semibold">
                        <td class="border-b border-[#F0F0EE] py-3 pr-4">
                            <div class="flex items-center gap-3">
                                <span class="grid h-9 w-9 shrink-0 place-items-center rounded-full bg-kuning-muda text-[13px] font-black">{{ a.nama[0] }}</span>
                                <div><p class="leading-tight font-extrabold">{{ a.nama }}<span v-if="a.saya" class="ml-1 text-[12px] font-semibold text-asap">(kamu)</span></p><p class="text-[12px] text-asap">{{ a.email }}</p></div>
                            </div>
                        </td>
                        <td class="border-b border-[#F0F0EE] py-3">
                            <span class="rounded-full px-2.5 py-1 text-[12px] font-extrabold" :class="a.super ? 'bg-tinta text-white' : 'bg-redup'">{{ a.peran }}</span>
                        </td>
                        <td class="border-b border-[#F0F0EE] py-3">{{ a.status === 'aktif' ? (a.terakhir ?? 'Belum pernah masuk') : '-' }}</td>
                        <td class="border-b border-[#F0F0EE] py-3">
                            <span class="rounded-full px-2.5 py-1 text-[12px] font-extrabold" :class="a.status === 'aktif' && !a.dua_langkah ? 'bg-kuning-muda' : status[a.status][1]">
                                {{ a.status === 'aktif' ? (a.dua_langkah ? 'Aktif' : 'Belum dipasang') : status[a.status][0] }}
                            </span>
                        </td>
                        <td class="relative border-b border-[#F0F0EE] py-3 text-right">
                            <button v-if="!a.saya" class="rounded-[10px] px-4 py-2 text-[13px] font-extrabold ring-1 ring-garis" @click="atur = atur === a.id ? null : a.id">Atur</button>
                            <div v-if="atur === a.id" class="absolute top-12 right-0 z-10 w-[240px] rounded-[14px] bg-white p-2 text-left shadow-lg ring-1 ring-garis">
                                <p class="px-3 pt-2 pb-1 text-[12px] font-bold text-asap">Ubah peran</p>
                                <button v-for="p in urutPeran" :key="p.id" class="block w-full rounded-[10px] px-3 py-2 text-left text-[13.5px] font-bold hover:bg-halaman" :class="p.id === a.peran_id ? 'text-asap' : ''" :disabled="p.id === a.peran_id" @click="ubahPeran(a, p.id)">
                                    {{ p.label }}<span v-if="p.id === a.peran_id"> (sekarang)</span>
                                </button>
                                <button v-if="a.status !== 'aktif'" class="mt-1 block w-full rounded-[10px] border-t border-garis px-3 py-2.5 text-left text-[13.5px] font-extrabold hover:bg-halaman" @click="undangUlang(a)">Kirim ulang undangan</button>
                            </div>
                        </td>
                    </tr>
                </tbody>
            </table></div>
        </section>

        <div v-if="buka" class="fixed inset-0 z-20 grid place-items-center bg-tinta/45 p-6" @click.self="buka = false">
            <form class="max-h-[calc(100dvh-48px)] w-full max-w-[440px] overflow-y-auto rounded-[20px] bg-white p-7" @submit.prevent="kirim">
                <div class="flex items-start">
                    <div>
                        <h2 class="font-judul text-[22px] font-extrabold">Tambah admin</h2>
                        <p class="mt-1 text-[13.5px] font-semibold text-asap">Undangan dikirim ke email. Admin baru wajib memasang kode 2 langkah.</p>
                    </div>
                    <button type="button" class="ml-auto grid h-9 w-9 shrink-0 place-items-center rounded-full ring-1 ring-garis" aria-label="Tutup" @click="buka = false"><PhX :size="16" /></button>
                </div>
                <label class="mt-5 block text-[13px] font-extrabold" for="nama">Nama</label>
                <input id="nama" v-model="form.nama" class="mt-1.5 h-12 w-full rounded-[12px] px-4 text-[15px] font-semibold ring-1 ring-garis outline-none focus:ring-2 focus:ring-tinta" />
                <p v-if="form.errors.nama" class="mt-1 text-[12.5px] font-bold text-merah">{{ form.errors.nama }}</p>
                <label class="mt-4 block text-[13px] font-extrabold" for="email">Email</label>
                <input id="email" v-model="form.email" type="email" class="mt-1.5 h-12 w-full rounded-[12px] px-4 text-[15px] font-semibold ring-1 ring-garis outline-none focus:ring-2 focus:ring-tinta" />
                <p v-if="form.errors.email" class="mt-1 text-[12.5px] font-bold text-merah">{{ form.errors.email }}</p>
                <p class="mt-4 text-[13px] font-extrabold">Peran</p>
                <label v-for="p in urutPeran" :key="p.id" class="mt-2 flex cursor-pointer items-center gap-3 rounded-[12px] px-4 py-2.5" :class="form.peran_id === p.id ? 'bg-halaman ring-1 ring-tinta' : 'ring-1 ring-garis'">
                    <input v-model="form.peran_id" type="radio" :value="p.id" class="h-4 w-4 accent-tinta" />
                    <span><span class="block text-[14px] font-extrabold">{{ p.label }}</span><span class="block text-[12px] font-semibold text-asap">{{ keterangan[p.name] }}</span></span>
                </label>
                <div class="mt-6 flex justify-end gap-2">
                    <button type="button" class="rounded-[10px] px-4 py-2.5 text-[13.5px] font-extrabold ring-1 ring-garis" @click="buka = false">Batal</button>
                    <button :disabled="form.processing" class="rounded-[10px] bg-tinta px-4 py-2.5 text-[13.5px] font-extrabold text-white disabled:opacity-60">Kirim undangan</button>
                </div>
            </form>
        </div>
    </LayoutAdmin>
</template>
