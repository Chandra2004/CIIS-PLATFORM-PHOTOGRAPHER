<script setup>
import { Head, Link, router } from '@inertiajs/vue3';
import { PhCheck, PhMinus, PhSealCheck } from '@phosphor-icons/vue';
import { computed, ref } from 'vue';
import LayoutAdmin from '@/Layouts/LayoutAdmin.vue';

// Layar A006, A007, dan A089: antrean pengajuan fotografer, terlama di atas, batas 2x24 jam.
// Di tab Menunggu, beberapa pengajuan bisa dicentang lalu disetujui sekaligus (aksi massal ALUR 5.3).
const props = defineProps({ tab: String, daftar: Array, jumlah: Object });
const dipilih = ref([]);
const semua = computed(() => props.daftar.length > 0 && dipilih.value.length === props.daftar.length);
const pilihSemua = () => (dipilih.value = semua.value ? [] : props.daftar.map((p) => p.id));
const memproses = ref(false);
const setujuiMassal = () => {
    if (!confirm(`Setujui ${dipilih.value.length} pengajuan sekaligus? Pastikan semua bagian sudah kamu periksa.`)) return;
    router.post('/admin/verifikasi/setujui-massal', { ids: dipilih.value }, {
        onStart: () => (memproses.value = true),
        onFinish: () => {
            memproses.value = false;
            dipilih.value = [];
        },
    });
};
const tabs = [
    { kunci: 'menunggu', label: 'Menunggu' },
    { kunci: 'disetujui', label: 'Disetujui' },
    { kunci: 'ditolak', label: 'Perlu perbaikan' },
];
const label = { menunggu: 'Menunggu', verifikasi_ulang: 'Verifikasi ulang', disetujui: 'Disetujui', daftar_tunggu: 'Daftar tunggu', perlu_perbaikan: 'Perlu perbaikan' };
const warna = { menunggu: 'bg-kuning-muda', verifikasi_ulang: 'bg-kuning-muda', disetujui: 'bg-hijau-muda text-hijau', daftar_tunggu: 'bg-redup', perlu_perbaikan: 'bg-merah-muda text-merah' };
</script>

<template>
    <Head title="Verifikasi fotografer" />
    <LayoutAdmin judul="Verifikasi fotografer" sub="Pengajuan fotografer baru">
        <div class="mb-5 flex flex-wrap items-center gap-x-2 gap-y-3">
            <Link
                v-for="t in tabs"
                :key="t.kunci"
                :href="`/admin/verifikasi?tab=${t.kunci}`"
                class="shrink-0 rounded-full px-4 py-2 text-[13px] whitespace-nowrap"
                :class="tab === t.kunci ? 'bg-tinta font-extrabold text-white' : 'bg-white font-bold ring-1 ring-garis'"
            >{{ t.label }} ({{ jumlah[t.kunci] }})</Link>
            <span class="w-full text-[13px] font-bold text-asap md:ml-auto md:w-auto">Terlama di atas, batas 2x24 jam</span>
        </div>
        <div v-if="dipilih.length" class="mb-4 flex items-center gap-3 rounded-[14px] bg-tinta px-5 py-3 text-white">
            <button class="grid h-5 w-5 place-items-center rounded-[5px] bg-white text-tinta" aria-label="Batalkan pilihan" @click="dipilih = []"><PhMinus :size="12" weight="bold" /></button>
            <span class="text-[14px] font-extrabold">{{ dipilih.length }} dipilih</span>
            <button :disabled="memproses" class="ml-auto rounded-[10px] bg-white px-4 py-2 text-[13px] font-extrabold text-tinta disabled:opacity-60" @click="setujuiMassal">Setujui</button>
            <button class="px-2 text-[13px] font-extrabold text-white/80" @click="dipilih = []">Batal</button>
        </div>
        <section class="rounded-[16px] bg-white p-5 ring-1 ring-garis">
            <div v-if="!daftar.length" class="flex h-[360px] flex-col items-center justify-center text-center">
                <span class="grid h-16 w-16 place-items-center rounded-full bg-halaman"><PhSealCheck :size="28" /></span>
                <p class="mt-4 text-[18px] font-black">Tidak ada pengajuan</p>
                <p class="mt-1 text-[14px] font-semibold text-asap">Pengajuan baru akan muncul di sini.</p>
            </div>
            <div v-else class="overflow-x-auto"><table class="w-full min-w-[640px]">
                <thead>
                    <tr class="text-left text-[12px] font-bold text-asap">
                        <th v-if="tab === 'menunggu'" class="w-10 border-b border-garis pb-2.5">
                            <button class="grid h-5 w-5 place-items-center rounded-[5px] ring-1 ring-garis" :class="semua ? 'bg-tinta text-white ring-tinta' : ''" aria-label="Pilih semua" @click="pilihSemua">
                                <PhCheck v-if="semua" :size="12" weight="bold" />
                            </button>
                        </th>
                        <th class="border-b border-garis pb-2.5">Fotografer</th><th class="border-b border-garis pb-2.5">Kota</th>
                        <th class="border-b border-garis pb-2.5">Masuk</th><th class="border-b border-garis pb-2.5">Sisa waktu</th>
                        <th class="border-b border-garis pb-2.5">Status</th><th class="border-b border-garis pb-2.5"></th>
                    </tr>
                </thead>
                <tbody>
                    <tr v-for="p in daftar" :key="p.id" class="text-[13.5px] font-semibold">
                        <td v-if="tab === 'menunggu'" class="border-b border-[#F0F0EE] py-3">
                            <input v-model="dipilih" type="checkbox" :value="p.id" class="h-5 w-5 accent-tinta" :aria-label="`Pilih ${p.nama}`" />
                        </td>
                        <td class="border-b border-[#F0F0EE] py-3 pr-4">
                            <div class="flex items-center gap-3">
                                <span class="grid h-9 w-9 shrink-0 place-items-center rounded-full bg-kuning-muda text-[13px] font-black">{{ p.nama[0] }}</span>
                                <div><p class="leading-tight font-extrabold">{{ p.nama }}</p><p class="text-[12px] text-asap">{{ p.kategori.join(', ') }}</p></div>
                            </div>
                        </td>
                        <td class="border-b border-[#F0F0EE] py-3">{{ p.kota }}</td>
                        <td class="border-b border-[#F0F0EE] py-3">{{ p.masuk }}</td>
                        <td class="border-b border-[#F0F0EE] py-3 font-extrabold">{{ tab === 'menunggu' && p.sisa_jam !== null ? `${p.sisa_jam} jam` : '-' }}</td>
                        <td class="border-b border-[#F0F0EE] py-3"><span class="rounded-full px-2.5 py-1 text-[12px] font-extrabold" :class="warna[p.status]">{{ label[p.status] }}</span></td>
                        <td class="border-b border-[#F0F0EE] py-3 text-right">
                            <Link :href="`/admin/verifikasi/${p.id}`" class="rounded-[10px] px-4 py-2 text-[13px] font-extrabold ring-1 ring-garis">Periksa</Link>
                        </td>
                    </tr>
                </tbody>
            </table></div>
        </section>
    </LayoutAdmin>
</template>
