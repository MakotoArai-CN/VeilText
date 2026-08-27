import { defineConfig } from "vite";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, "../..");

export default defineConfig({
  root: __dirname,
  publicDir: "public",
  resolve: {
    alias: {
      "@veiltext/core": path.resolve(root, "packages/core"),
      "@veiltext/ui": path.resolve(root, "packages/ui"),
    },
  },
  server: {
    port: 5178,
    fs: { allow: [root] },
  },
  build: {
    outDir: path.resolve(root, "web/dist"),
    emptyOutDir: true,
    assetsInlineLimit: 0,
  },
});
