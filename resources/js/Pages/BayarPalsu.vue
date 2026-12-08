<script setup>
import { Head, router } from '@inertiajs/vue3';
import { PhCheckCircle, PhFlask, PhHourglass, PhWarningCircle } from '@phosphor-icons/vue';
import { computed, onMounted, onUnmounted, ref } from 'vue';

// Simulasi Midtrans Snap untuk laptop (PAYMENT_DRIVER=palsu). Bentuknya mengikuti Snap: nominal, nomor pesanan,
// hitung mundur, dan pilihan metode. Hasilnya dikirim sebagai notifikasi bertanda tangan, sama seperti webhook asli.
const props = defineProps({ id: String, nominal: Number, status: String, statusPesanan: String, batas: String, barang: String });

const metode = ref('qris');
const memproses = ref(false);
const sisa = ref(0);
let jam;
const hitung = () => (sisa.value = props.batas ? Math.max(0, Math.floor((new Date(props.batas) - Date.now()) / 1000)) : 0);
onMounted(() => {
    hitung();
    jam = setInterval(hitung, 1000);
});
onUnmounted(() => clearInterval(jam));

const rupiah = (n) => 'Rp' + n.toLocaleString('id-ID');
const mmss = computed(() => `${String(Math.floor(sisa.value / 60)).padStart(2, '0')}:${String(sisa.value % 60).padStart(2, '0')}`);
const pilihan = [
    ['qris', 'QRIS'],
    ['gopay', 'GoPay'],
    ['bank_transfer', 'BCA virtual account'],
    ['cstore', 'Indomaret'],
];
const kirim = (hasil) => router.post(`/bayar-palsu/${props.id}`, { hasil, metode: metode.value }, {
    preserveScroll: true,
    onStart: () => (memproses.value = true),
    onFinish: () => (memproses.value = false),
});
</script>

<template>
    <Head title="Pembayaran" />
    <div class="min-h-dvh bg-halaman">
        <div class="mx-auto max-w-[480px] bg-white pb-10 min-h-dvh">
            <div class="flex items-center gap-2 bg-kuning px-5 py-3 text-[13px] font-extrabold">
                <PhFlask :size="18" weight="bold" /> Simulasi pembayaran di laptop, bukan Midtrans
            </div>
            <div class="border-b border-garis px-5 py-6">
                <p class="text-[13px] font-semibold text-asap">{{ barang }}</p>
                <p class="mt-1 font-judul text-[30px] font-extrabold">{{ rupiah(nominal) }}</p>
                <p class="mt-1 text-[12.5px] font-semibold text-asap">Order ID {{ id }}</p>
                <p v-if="status !== 'settlement' && sisa > 0" class="mt-3 inline-block rounded-full bg-halaman px-3 py-1 text-[13px] font-extrabold">Bayar dalam {{ mmss }}</p>
            </div>

            <div v-if="status === 'settlement'" class="px-5 py-10 text-center">
                <PhCheckCircle :size="56" weight="fill" class="mx-auto text-hijau" />
                <p class="mt-4 font-judul text-[22px] font-extrabold">Pembayaran berhasil</p>
                <p class="mt-1 text-[14px] font-semibold text-asap">Status pesanan: {{ statusPesanan }}. Tutup halaman ini untuk kembali ke Ciis.</p>
            </div>
            <div v-else-if="statusPesanan === 'Kedaluwarsa' || statusPesanan === 'Dibatalkan'" class="px-5 py-10 text-center">
                <PhHourglass :size="56" class="mx-auto text-asap" />
                <p class="mt-4 font-judul text-[22px] font-extrabold">Pesanan {{ statusPesanan.toLowerCase() }}</p>
                <p class="mt-1 text-[14px] font-semibold text-asap">Tutup halaman ini untuk kembali ke Ciis.</p>
            </div>
            <template v-else>
                <div v-if="status === 'deny'" class="mx-5 mt-5 flex items-start gap-2.5 rounded-[12px] bg-merah-muda p-3.5 text-[13px] font-semibold text-merah">
                    <PhWarningCircle :size="17" weight="fill" class="mt-0.5 shrink-0" /> Pembayaran ditolak. Coba metode lain.
                </div>
                <div v-if="status === 'pending'" class="mx-5 mt-5 rounded-[12px] bg-kuning-muda p-3.5 text-[13px] font-semibold">
                    Pembayaran sedang diproses. Pilih hasil akhirnya di bawah.
                </div>
                <p class="px-5 pt-6 text-[14px] font-extrabold">Metode bayar</p>
                <div class="mt-2 px-5">
                    <label v-for="[nilai, label] in pilihan" :key="nilai" class="flex cursor-pointer items-center justify-between border-b border-garis py-4 text-[15px] font-bold">
                        {{ label }}
                        <input v-model="metode" type="radio" :value="nilai" class="size-5 accent-tinta" />
                    </label>
                </div>
                <div class="mt-6 space-y-2.5 px-5">
                    <button :disabled="memproses" class="h-14 w-full rounded-full bg-kuning text-[16px] font-extrabold disabled:opacity-60" @click="kirim('berhasil')">Bayar {{ rupiah(nominal) }}</button>
                    <button :disabled="memproses" class="h-12 w-full rounded-full ring-1 ring-garis text-[14px] font-extrabold disabled:opacity-60" @click="kirim('gagal')">Simulasikan: ditolak bank</button>
                    <button :disabled="memproses" class="h-12 w-full rounded-full ring-1 ring-garis text-[14px] font-extrabold disabled:opacity-60" @click="kirim('diproses')">Simulasikan: masih diproses</button>
                    <button :disabled="memproses" class="h-12 w-full rounded-full ring-1 ring-garis text-[14px] font-extrabold disabled:opacity-60" @click="kirim('kedaluwarsa')">Simulasikan: waktu bayar habis</button>
                </div>
            </template>
        </div>
    </div>
</template>
