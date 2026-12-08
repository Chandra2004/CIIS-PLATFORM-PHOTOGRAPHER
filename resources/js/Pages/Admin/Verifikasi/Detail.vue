<script setup>
import { Head, Link, router, useForm } from '@inertiajs/vue3';
import { PhCheck, PhIdentificationCard, PhUserFocus, PhX } from '@phosphor-icons/vue';
import { computed, reactive, ref } from 'vue';
import LayoutAdmin from '@/Layouts/LayoutAdmin.vue';

// Layar A008 sampai A011: periksa tiap bagian, lalu Setujui atau Tolak dengan alasan per bagian.
const props = defineProps({ p: Object });
const bagian = [
    { kunci: 'basics', judul: 'Data diri dan layanan' },
    { kunci: 'identity', judul: 'Foto KTP dan cek wajah' },
    { kunci: 'portfolio', judul: '6 foto terbaik' },
];
const menunggu = computed(() => ['menunggu', 'verifikasi_ulang'].includes(props.p.status));
const dicek = reactive(Object.fromEntries(bagian.map((b) => [b.kunci, false])));
const jumlahDicek = computed(() => Object.values(dicek).filter(Boolean).length);
const fotoBesar = ref(null);
const tolakTerbuka = ref(false);
const pilihTolak = reactive({});
const formTolak = useForm({ alasan: {} });
const setujui = useForm({});
const namaAlat = { kamera: 'Kamera', lensa: 'Lensa', flash: 'Flash', cadangan: 'Cadangan' };

const kirimTolak = () => {
    formTolak.alasan = Object.fromEntries(Object.entries(pilihTolak).filter(([, v]) => v !== undefined && v !== null && v !== false));
    formTolak.post(`/admin/verifikasi/${props.p.id}/tolak`, { onSuccess: () => (tolakTerbuka.value = false) });
};
const kirimSetuju = () => setujui.post(`/admin/verifikasi/${props.p.id}/setujui`);
const centangTolak = (kunci) => {
    if (kunci in pilihTolak) delete pilihTolak[kunci];
    else pilihTolak[kunci] = '';
};
</script>

<template>
    <Head :title="`Pengajuan ${p.nama}`" />
    <LayoutAdmin judul="Pengajuan fotografer" :sub="`Verifikasi / ${p.nama}`">
        <section class="flex items-center gap-4 rounded-[16px] bg-white p-5 ring-1 ring-garis">
            <span class="grid h-14 w-14 place-items-center rounded-full bg-kuning-muda text-[20px] font-black">{{ p.nama[0] }}</span>
            <div class="flex-1">
                <h2 class="font-judul text-[20px] font-extrabold">{{ p.nama }}</h2>
                <div class="mt-1.5 flex flex-wrap gap-1.5">
                    <span v-for="j in p.basics.kategori" :key="j" class="rounded-full bg-halaman px-2.5 py-1 text-[12px] font-extrabold">{{ j }}</span>
                    <span class="rounded-full bg-halaman px-2.5 py-1 text-[12px] font-extrabold">{{ p.basics.kota }}</span>
                </div>
            </div>
            <div class="text-right text-[13px] font-semibold text-asap">
                <p>Masuk {{ p.masuk }}</p>
                <p v-if="menunggu" class="font-extrabold text-tinta">Batas {{ p.sisa_jam }} jam lagi</p>
            </div>
        </section>

        <div class="mt-5 grid grid-cols-1 gap-5 xl:grid-cols-[1fr_360px]">
            <div class="space-y-4">
                <section v-for="b in bagian" :key="b.kunci" class="rounded-[16px] bg-white p-5 ring-1 ring-garis">
                    <div class="flex items-center gap-3">
                        <label v-if="menunggu" class="flex cursor-pointer items-center">
                            <input v-model="dicek[b.kunci]" type="checkbox" class="h-5 w-5 accent-tinta" :aria-label="`${b.judul} sesuai`" />
                        </label>
                        <h3 class="flex-1 text-[15px] font-black">{{ b.judul }}</h3>
                        <span
                            class="rounded-full px-2.5 py-1 text-[12px] font-extrabold"
                            :class="!p.kelengkapan[b.kunci].lengkap ? 'bg-merah-muda text-merah' : dicek[b.kunci] ? 'bg-hijau-muda text-hijau' : 'bg-redup text-asap'"
                        >{{ !p.kelengkapan[b.kunci].lengkap ? 'Belum lengkap' : dicek[b.kunci] ? 'Sesuai' : 'Belum diperiksa' }}</span>
                    </div>
                    <p v-if="p.review_notes[b.kunci]" class="mt-3 rounded-[10px] bg-merah-muda px-3 py-2 text-[13px] font-semibold text-merah">Alasan sebelumnya: {{ p.review_notes[b.kunci] }}</p>

                    <p v-if="b.kunci === 'basics'" class="mt-3 text-[13.5px] font-semibold text-asap">
                        {{ p.basics.kategori.join(', ') }}. Domisili {{ p.basics.kota }}, area dasar {{ p.basics.kecamatan }}.
                        {{ p.basics.nomor_hp }} · {{ p.basics.email }}<span v-if="p.basics.instagram"> · Instagram {{ p.basics.instagram }}</span>
                    </p>
                    <div v-if="b.kunci === 'identity'" class="mt-4 flex gap-3">
                        <button type="button" class="h-24 w-36 overflow-hidden rounded-[12px] bg-halaman ring-1 ring-garis" @click="fotoBesar = p.identity.ktp_url">
                            <img v-if="p.identity.ktp_url" :src="p.identity.ktp_url" alt="Foto KTP" class="h-full w-full object-cover" />
                            <span v-else class="grid h-full place-items-center"><PhIdentificationCard :size="22" /></span>
                        </button>
                        <button type="button" class="h-24 w-24 overflow-hidden rounded-[12px] bg-halaman ring-1 ring-garis" @click="fotoBesar = p.identity.selfie_url">
                            <img v-if="p.identity.selfie_url" :src="p.identity.selfie_url" alt="Selfie" class="h-full w-full object-cover" />
                            <span v-else class="grid h-full place-items-center"><PhUserFocus :size="22" /></span>
                        </button>
                        <div class="text-[13px] leading-relaxed font-semibold text-asap">
                            <p>NIK <b class="text-tinta">{{ p.identity.nik }}</b></p>
                            <p>Cek wajah di HP: <b :class="p.identity.cek_wajah ? 'text-hijau' : 'text-merah'">{{ p.identity.cek_wajah ? 'lolos' : 'belum' }}</b></p>
                            <p class="mt-1 text-[12px]">Cocokkan wajah di selfie dengan foto KTP.</p>
                        </div>
                    </div>
                    <div v-if="b.kunci === 'portfolio'" class="mt-3">
                        <div class="flex flex-wrap gap-2">
                            <button v-for="f in p.portfolio.foto" :key="f" type="button" class="h-20 w-20 overflow-hidden rounded-[10px]" @click="fotoBesar = f"><img :src="f" alt="" class="h-full w-full object-cover" /></button>
                        </div>
                        <p class="mt-3 text-[13px] font-semibold text-asap">Kamera DSLR atau mirrorless milik sendiri: <b :class="p.portfolio.kamera_sendiri ? 'text-hijau' : 'text-merah'">{{ p.portfolio.kamera_sendiri ? 'dinyatakan' : 'belum' }}</b></p>
                    </div>
                    <ul v-if="!p.kelengkapan[b.kunci].lengkap" class="mt-3 space-y-1 text-[12.5px] font-semibold text-merah">
                        <li v-for="k in p.kelengkapan[b.kunci].kurang" :key="k">{{ k }}</li>
                    </ul>
                </section>
            </div>

            <aside class="h-fit rounded-[16px] bg-white p-5 ring-1 ring-garis xl:sticky xl:top-8">
                <template v-if="menunggu">
                    <div class="flex items-center justify-between">
                        <h3 class="text-[15px] font-black">Hasil pemeriksaan</h3>
                        <span class="angka text-[13px] font-extrabold">{{ jumlahDicek }} dari 6</span>
                    </div>
                    <div class="mt-3 h-2 overflow-hidden rounded-full bg-redup"><div class="h-full rounded-full bg-kuning" :style="{ width: `${(jumlahDicek / 6) * 100}%` }"></div></div>
                    <p class="mt-2 text-[12.5px] font-semibold text-asap">Centang semua bagian untuk menyetujui.</p>
                    <div class="mt-5 flex gap-2">
                        <button type="button" class="inline-flex items-center gap-1.5 rounded-[10px] px-4 py-2.5 text-[13px] font-extrabold ring-1 ring-garis" @click="tolakTerbuka = true">
                            <PhX :size="15" /> Tolak
                        </button>
                        <button
                            type="button"
                            :disabled="jumlahDicek < 6 || setujui.processing"
                            class="inline-flex flex-1 items-center justify-center gap-1.5 rounded-[10px] bg-tinta px-4 py-2.5 text-[13px] font-extrabold text-white disabled:bg-redup disabled:text-asap"
                            @click="kirimSetuju"
                        >
                            <PhCheck :size="15" /> Setujui
                        </button>
                    </div>
                </template>
                <template v-else>
                    <h3 class="text-[15px] font-black">Sudah diperiksa</h3>
                    <p class="mt-2 text-[13px] font-semibold text-asap">Status sekarang: {{ p.status.replaceAll('_', ' ') }}.</p>
                    <Link href="/admin/verifikasi" class="mt-4 inline-block rounded-[10px] px-4 py-2.5 text-[13px] font-extrabold ring-1 ring-garis">Kembali ke antrean</Link>
                </template>
            </aside>
        </div>

        <!-- A009: foto KTP, selfie, alat, atau portofolio dalam ukuran besar -->
        <div v-if="fotoBesar" class="fixed inset-0 z-40 flex items-center justify-center bg-tinta/70 p-10" @click="fotoBesar = null">
            <img :src="fotoBesar" alt="" class="max-h-full max-w-full rounded-[16px]" />
        </div>

        <!-- A010: tolak dengan alasan per bagian -->
        <div v-if="tolakTerbuka" class="fixed inset-0 z-40 flex items-center justify-center bg-tinta/40">
            <div class="w-[520px] rounded-[20px] bg-white p-7 shadow-xl">
                <div class="flex items-start justify-between gap-4">
                    <div><h2 class="font-judul text-[20px] font-extrabold">Tolak pengajuan</h2><p class="mt-1 text-[14px] font-semibold text-asap">Tulis alasan di tiap bagian.</p></div>
                    <button type="button" class="grid h-9 w-9 place-items-center rounded-full ring-1 ring-garis" aria-label="Tutup" @click="tolakTerbuka = false"><PhX :size="15" /></button>
                </div>
                <div class="mt-4 space-y-1">
                    <div v-for="b in bagian" :key="b.kunci">
                        <label class="flex cursor-pointer items-center gap-3 py-2 text-[13.5px] font-bold">
                            <input type="checkbox" class="h-5 w-5 accent-tinta" :checked="b.kunci in pilihTolak" @change="centangTolak(b.kunci)" />{{ b.judul }}
                        </label>
                        <input
                            v-if="b.kunci in pilihTolak"
                            v-model="pilihTolak[b.kunci]"
                            :placeholder="`Alasan, contoh: ${b.kunci === 'portofolio' ? '3 foto milik orang lain.' : 'Foto kurang jelas.'}`"
                            class="mb-2 h-11 w-full rounded-[12px] px-4 text-[13.5px] font-semibold ring-1 ring-garis outline-none focus:ring-2 focus:ring-tinta"
                        />
                    </div>
                </div>
                <p v-if="Object.keys(formTolak.errors).length" class="mt-2 text-[13px] font-semibold text-merah">{{ Object.values(formTolak.errors)[0] }}</p>
                <p class="mt-3 text-[12.5px] font-semibold text-asap">Fotografer bisa memperbaiki lalu mengajukan ulang.</p>
                <div class="mt-6 flex justify-end gap-2">
                    <button type="button" class="rounded-[10px] px-4 py-2.5 text-[13px] font-extrabold ring-1 ring-garis" @click="tolakTerbuka = false">Batal</button>
                    <button type="button" :disabled="formTolak.processing" class="rounded-[10px] bg-tinta px-4 py-2.5 text-[13px] font-extrabold text-white disabled:bg-redup" @click="kirimTolak">Tolak pengajuan</button>
                </div>
            </div>
        </div>
    </LayoutAdmin>
</template>
