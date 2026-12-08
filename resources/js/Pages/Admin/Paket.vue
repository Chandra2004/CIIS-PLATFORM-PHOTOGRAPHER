<script setup>
import { Head, router, usePage } from '@inertiajs/vue3';
import { PhPackage } from '@phosphor-icons/vue';
import { ref } from 'vue';
import LayoutAdmin from '@/Layouts/LayoutAdmin.vue';

// Antrean Periksa paket (ALUR 5.3): harga di luar kisaran wajar kategori. Paket tetap tampil selama diperiksa.
defineProps({ daftar: Array });
const page = usePage();
const rupiah = (n) => 'Rp' + n.toLocaleString('id-ID');
const dibuka = ref(null);
const alasan = ref('');
const memproses = ref(false);
const opsi = { preserveScroll: true, onStart: () => (memproses.value = true), onFinish: () => (memproses.value = false) };
const wajar = (k) => router.post(`/admin/paket/${k.id}/wajar`, {}, opsi);
const mintaUbah = (k) =>
    router.post(`/admin/paket/${k.id}/minta-ubah`, { alasan: alasan.value }, {
        ...opsi,
        onSuccess: () => {
            dibuka.value = null;
            alasan.value = '';
        },
    });
</script>

<template>
    <Head title="Periksa paket" />
    <LayoutAdmin judul="Periksa paket" sub="Harga di luar kisaran wajar kategori">
        <p class="mb-5 text-[13px] font-bold text-asap">Terlama di atas. Paket tetap tampil di aplikasi selama diperiksa.</p>
        <section class="rounded-[16px] bg-white p-5 ring-1 ring-garis">
            <div v-if="!daftar.length" class="flex h-[360px] flex-col items-center justify-center text-center">
                <span class="grid h-16 w-16 place-items-center rounded-full bg-halaman"><PhPackage :size="28" /></span>
                <p class="mt-4 text-[18px] font-black">Tidak ada paket untuk diperiksa</p>
                <p class="mt-1 text-[14px] font-semibold text-asap">Paket dengan harga di luar kisaran wajar akan muncul di sini.</p>
            </div>
            <div v-else class="overflow-x-auto"><table class="w-full min-w-[760px]">
                <thead>
                    <tr class="text-left text-[12px] font-bold text-asap">
                        <th class="border-b border-garis pb-2.5">Paket</th><th class="border-b border-garis pb-2.5">Fotografer</th>
                        <th class="border-b border-garis pb-2.5">Harga</th><th class="border-b border-garis pb-2.5">Kisaran wajar</th>
                        <th class="border-b border-garis pb-2.5">Masuk</th><th class="border-b border-garis pb-2.5"></th>
                    </tr>
                </thead>
                <tbody>
                    <template v-for="k in daftar" :key="k.id">
                        <tr class="text-[13.5px] font-semibold">
                            <td class="border-b border-[#F0F0EE] py-3 pr-4">
                                <p class="leading-tight font-extrabold">{{ k.nama }}</p>
                                <p class="text-[12px] text-asap">{{ k.kategori }} · {{ k.jam }} jam · {{ k.foto }} foto edit<span v-if="k.keterangan"> · {{ k.keterangan }}</span></p>
                            </td>
                            <td class="border-b border-[#F0F0EE] py-3">{{ k.fotografer }}</td>
                            <td class="border-b border-[#F0F0EE] py-3 font-extrabold">{{ rupiah(k.harga) }}</td>
                            <td class="border-b border-[#F0F0EE] py-3 text-asap">{{ rupiah(k.kisaran[0]) }} sampai {{ rupiah(k.kisaran[1]) }}</td>
                            <td class="border-b border-[#F0F0EE] py-3">{{ k.masuk }}</td>
                            <td class="border-b border-[#F0F0EE] py-3 text-right whitespace-nowrap">
                                <button :disabled="memproses" class="rounded-[10px] bg-tinta px-4 py-2 text-[13px] font-extrabold text-white disabled:opacity-60" @click="wajar(k)">Tandai wajar</button>
                                <button class="ml-2 rounded-[10px] px-4 py-2 text-[13px] font-extrabold ring-1 ring-garis" @click="dibuka = dibuka === k.id ? null : k.id">Minta ubah</button>
                            </td>
                        </tr>
                        <tr v-if="dibuka === k.id">
                            <td colspan="6" class="border-b border-[#F0F0EE] py-3">
                                <label :for="`alasan-${k.id}`" class="text-[12px] font-bold text-asap">Alasan untuk fotografer</label>
                                <div class="mt-1 flex gap-2">
                                    <input :id="`alasan-${k.id}`" v-model="alasan" maxlength="200" class="flex-1 rounded-[10px] px-3 py-2 text-[13.5px] ring-1 ring-garis" placeholder="Contoh: harga terlalu murah untuk 3 jam prewedding" />
                                    <button :disabled="memproses" class="rounded-[10px] bg-tinta px-4 py-2 text-[13px] font-extrabold text-white disabled:opacity-60" @click="mintaUbah(k)">Kirim</button>
                                </div>
                                <p v-if="page.props.errors?.alasan" class="mt-1 text-[12px] font-bold text-merah">{{ page.props.errors.alasan }}</p>
                            </td>
                        </tr>
                    </template>
                </tbody>
            </table></div>
        </section>
    </LayoutAdmin>
</template>
