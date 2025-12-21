import { defineConfig } from 'vite';
import vue from '@vitejs/plugin-vue';

export default defineConfig({
  plugins: [vue()],
  server: {
    port: 8080,
    proxy: {
      '/api': 'http://api:3000',
      '/ws': {
        target: 'ws://api:3000',
        ws: true
      }
    }
  }
});
