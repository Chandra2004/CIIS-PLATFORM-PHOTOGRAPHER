<script setup>
// Kerangka halaman masuk admin (layar A001): foto acara di kiri, kartu formulir di kanan.
</script>

<template>
    <div class="flex min-h-screen bg-white">
        <div class="relative hidden w-[700px] shrink-0 overflow-hidden lg:block">
            <img src="/img/acara-ramai.jpg" alt="" class="h-full w-full object-cover" />
            <div class="absolute inset-0 bg-gradient-to-t from-tinta/80 via-tinta/20 to-transparent"></div>
            <div class="absolute right-14 bottom-14 left-14 text-white">
                <img src="/img/ciis-ikon.png" alt="" class="h-14 w-14 rounded-[14px]" />
                <p class="mt-5 font-judul text-[34px] leading-tight font-extrabold">Tinggal bilang ciis.</p>
                <p class="mt-2 text-[16px] font-semibold text-white/80">Panel admin Ciis.</p>
            </div>
        </div>
        <div class="flex flex-1 items-center justify-center bg-halaman p-6">
            <div class="w-full max-w-[420px] rounded-[20px] bg-white p-10 ring-1 ring-garis">
                <div class="flex items-center gap-2">
                    <img src="/img/ciis-logo.png" alt="ciis" class="h-7 w-auto" />
                    <span class="rounded-[6px] bg-redup px-1.5 py-0.5 text-[11px] font-extrabold text-asap">admin</span>
                </div>
                <slot />
            </div>
        </div>
    </div>
</template>
