import { defineConfig } from "vite";
export default defineConfig({
  publicDir: false,
  base: "/ui/",
  esbuild: { jsx: "automatic" },
  build: {
    outDir: "public/ui",
    rollupOptions: {
      input: "web/main.tsx",
      output: {
        entryFileNames: "app.js",
        assetFileNames: (info) =>
          info.name?.endsWith(".css") ? "app.css" : "[name][extname]",
      },
    },
  },
});
