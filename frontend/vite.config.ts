import { defineConfig } from "vite";
import vue from "@vitejs/plugin-vue";
export default defineConfig({
  plugins: [vue()],
  server: {
    host: "127.0.0.1",
    port: 5173,
    proxy: { "/api": "http://127.0.0.1:18081" },
  },
  build: {
    rollupOptions: {
      output: { manualChunks: { ui: ["element-plus"], charts: ["echarts"] } },
    },
  },
});
