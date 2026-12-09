<script setup>
import { Head, Link } from '@inertiajs/vue3';
import { PhCamera, PhSealCheck } from '@phosphor-icons/vue';
import LayoutAdmin from '@/Layouts/LayoutAdmin.vue';

// Layar A004. Kartu keluhan, pesanan, dan peringatan ditambahkan bersama fiturnya.
defineProps({ sapaan: String, tanggal: String, pengajuan_menunggu: Number, terlama_jam: Number, fotografer_aktif: Number, perlu_tindakan: Array });
</script>

<template>
    <Head title="Beranda" />
    <LayoutAdmin :judul="sapaan" :sub="tanggal">
        <div class="grid grid-cols-2 gap-5 xl:grid-cols-4">
            <section class="rounded-[16px] bg-white p-5 ring-1 ring-garis">
                <div class="flex items-center justify-between">
                    <p class="text-[13px] font-bold text-asap">Pengajuan menunggu</p>
                    <span class="grid h-9 w-9 place-items-center rounded-[10px] bg-kuning-muda"><PhSealCheck :size="18" /></span>
                </div>
                <p class="angka mt-2 text-[32px] leading-none font-black">{{ pengajuan_menunggu }}</p>
                <p class="mt-2 text-[12px] font-semibold text-asap">{{ terlama_jam === null ? 'Tidak ada antrean' : `Paling lama masuk ${terlama_jam} jam lalu` }}</p>
            </section>
            <section class="rounded-[16px] bg-white p-5 ring-1 ring-garis">
                <div class="flex items-center justify-between">
                    <p class="text-[13px] font-bold text-asap">Fotografer aktif</p>
                    <span class="grid h-9 w-9 place-items-center rounded-[10px] bg-halaman"><PhCamera :size="18" /></span>
                </div>
                <p class="angka mt-2 text-[32px] leading-none font-black">{{ fotografer_aktif }}</p>
                <p class="mt-2 text-[12px] font-semibold text-asap">Sudah disetujui</p>
            </section>
        </div>
        <section class="mt-5 rounded-[16px] bg-white p-5 ring-1 ring-garis">
            <div class="mb-3 flex items-center justify-between">
                <h2 class="text-[15px] font-black">Perlu tindakan</h2>
                <span class="text-[13px] font-bold text-asap">Urut dari batas waktu</span>
            </div>
            <p v-if="!perlu_tindakan.length" class="py-8 text-center text-[14px] font-semibold text-asap">Semua pengajuan sudah diperiksa.</p>
            <div v-else class="overflow-x-auto"><table class="w-full min-w-[640px]">
                <thead>
                    <tr class="text-left text-[12px] font-bold text-asap">
                        <th class="border-b border-garis pb-2.5">Jenis</th><th class="border-b border-garis pb-2.5">Nama</th>
                        <th class="border-b border-garis pb-2.5">Masuk</th><th class="border-b border-garis pb-2.5">Batas</th><th class="border-b border-garis pb-2.5"></th>
                    </tr>
                </thead>
                <tbody>
                    <tr v-for="t in perlu_tindakan" :key="t.id" class="text-[13.5px] font-semibold">
                        <td class="border-b border-[#F0F0EE] py-3"><span class="rounded-full bg-kuning-muda px-2.5 py-1 text-[12px] font-extrabold">Pengajuan</span></td>
                        <td class="border-b border-[#F0F0EE] py-3 font-extrabold">{{ t.nama }}</td>
                        <td class="border-b border-[#F0F0EE] py-3">{{ t.masuk }}</td>
                        <td class="border-b border-[#F0F0EE] py-3">{{ t.sisa_jam }} jam</td>
                        <td class="border-b border-[#F0F0EE] py-3 text-right">
                            <Link :href="`/admin/verifikasi/${t.id}`" class="rounded-[10px] px-4 py-2 text-[13px] font-extrabold ring-1 ring-garis">Buka</Link>
                        </td>
                    </tr>
                </tbody>
            </table></div>
        </section>
    </LayoutAdmin>
</template>
