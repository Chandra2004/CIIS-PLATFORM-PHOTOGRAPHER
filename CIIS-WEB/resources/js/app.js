import '../css/app.css';
import { createInertiaApp } from '@inertiajs/vue3';
import { createApp, h } from 'vue';

createInertiaApp({
    title: (judul) => (judul ? `${judul} · Ciis admin` : 'Ciis admin'),
    resolve: (nama) => {
        const halaman = import.meta.glob('./Pages/**/*.vue', { eager: true });
        return halaman[`./Pages/${nama}.vue`];
    },
    setup({ el, App, props, plugin }) {
        createApp({ render: () => h(App, props) }).use(plugin).mount(el);
    },
    progress: { color: '#FFD23F' },
});
