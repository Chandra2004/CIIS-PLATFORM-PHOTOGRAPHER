<script setup>
import { nextTick, onMounted, ref } from 'vue';

// 6 kotak kode (Google Authenticator). Satu kolom tersembunyi menerima ketikan dan tempelan.
const nilai = defineModel({ type: String, default: '' });
defineProps({ salah: Boolean });
const emit = defineEmits(['lengkap']);
const kolom = ref(null);
const fokus = ref(false);
const ubah = (e) => {
    // Pakai nilai baru langsung: nilai defineModel baru berubah setelah induk menggambar ulang.
    const baru = e.target.value.replace(/\D/g, '').slice(0, 6);
    nilai.value = baru;
    e.target.value = baru;
    if (baru.length === 6) nextTick(() => emit('lengkap', baru));
};
onMounted(() => nextTick(() => kolom.value?.focus()));
</script>

<template>
    <label class="relative mt-7 flex cursor-text justify-between">
        <input
            ref="kolom"
            :value="nilai"
            inputmode="numeric"
            autocomplete="one-time-code"
            aria-label="Kode 6 digit"
            class="absolute inset-0 opacity-0"
            @input="ubah"
            @focus="fokus = true"
            @blur="fokus = false"
        />
        <span
            v-for="i in 6"
            :key="i"
            class="angka grid h-14 w-12 place-items-center rounded-[12px] text-[22px] font-black"
            :class="salah ? 'ring-2 ring-merah' : fokus && i - 1 === nilai.length ? 'ring-2 ring-tinta' : 'ring-1 ring-garis'"
        >{{ nilai[i - 1] ?? '' }}</span>
    </label>
</template>
