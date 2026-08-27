import { defineConfig } from "vite";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { copyFileSync, mkdirSync, existsSync, readFileSync, writeFileSync, readdirSync } from "node:fs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, "../..");
const outDir = path.resolve(root, "extension/dist");

function copyExtensionAssets() {
  return {
    name: "copy-extension-assets",
    closeBundle() {
      mkdirSync(outDir, { recursive: true });
      copyFileSync(path.resolve(__dirname, "public/manifest.json"), path.join(outDir, "manifest.json"));

      const wasmSrc = path.resolve(root, "packages/core/wasm/veiltext-core.wasm");
      mkdirSync(path.join(outDir, "wasm"), { recursive: true });
      copyFileSync(wasmSrc, path.join(outDir, "wasm/veiltext-core.wasm"));

      // Copy HTML shells and inject CSS + module scripts.
      const cssFiles = existsSync(path.join(outDir, "assets"))
        ? readdirSync(path.join(outDir, "assets")).filter((f) => f.endsWith(".css"))
        : [];
      const cssTags = cssFiles.map((f) => `    <link rel="stylesheet" href="./assets/${f}" />`).join("\n");

      for (const f of ["popup.html", "panel.html"]) {
        let html = readFileSync(path.resolve(__dirname, "public", f), "utf8");
        const script = f.replace(".html", ".js");
        if (!html.includes('rel="stylesheet"') && cssTags) {
          html = html.replace("</head>", `${cssTags}\n  </head>`);
        }
        html = html.replace(`./${script}`, `./${script}`);
        if (!html.includes(`src="./${script}"`)) {
          html = html.replace("</body>", `    <script type="module" src="./${script}"></script>\n  </body>`);
        }
        writeFileSync(path.join(outDir, f), html);
      }

      // Icons for toolbar / chrome://extensions management page
      const iconsSrc = path.resolve(__dirname, "public/icons");
      const iconsDst = path.join(outDir, "icons");
      mkdirSync(iconsDst, { recursive: true });
      if (existsSync(iconsSrc)) {
        for (const f of readdirSync(iconsSrc)) {
          if (f.endsWith(".png") || f.endsWith(".svg")) {
            copyFileSync(path.join(iconsSrc, f), path.join(iconsDst, f));
          }
        }
      }

      // Finalize manifest for Chrome + Firefox.
      // - content.js is IIFE (classic script)
      // - background: Chrome uses service_worker; Firefox MV3 also accepts scripts[]
      const manifestPath = path.join(outDir, "manifest.json");
      const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
      if (!manifest.browser_specific_settings) {
        manifest.browser_specific_settings = {
          gecko: {
            id: "veiltext@local",
            strict_min_version: "128.0",
            data_collection_permissions: { required: ["none"] },
          },
        };
      }
      if (manifest.background) {
        // Chrome MV3 rejects background.scripts together with service_worker
        // ("无法加载清单"). Firefox 128+ accepts service_worker.
        manifest.background = {
          service_worker: "background.js",
          type: "module",
        };
      }
      writeFileSync(manifestPath, JSON.stringify(manifest, null, 2) + "\n");
    },
  };
}

export default defineConfig({
  root: __dirname,
  publicDir: false,
  resolve: {
    alias: {
      "@veiltext/core": path.resolve(root, "packages/core"),
      "@veiltext/ui": path.resolve(root, "packages/ui"),
    },
  },
  build: {
    outDir,
    emptyOutDir: true,
    assetsInlineLimit: 0,
    cssCodeSplit: false,
    rollupOptions: {
      // content.js is built separately as IIFE via esbuild (MV3 content_scripts).
      input: {
        popup: path.resolve(__dirname, "src/popup.js"),
        background: path.resolve(__dirname, "src/background.js"),
        panel: path.resolve(__dirname, "src/panel.js"),
      },
      output: {
        entryFileNames: "[name].js",
        chunkFileNames: "chunks/[name]-[hash].js",
        assetFileNames: "assets/[name]-[hash][extname]",
        format: "es",
      },
    },
    target: "esnext",
    minify: false,
  },
  plugins: [
    copyExtensionAssets(),
    {
      name: "bundle-content-iife",
      async closeBundle() {
        const { build } = await import("esbuild");
        const contentEntry = path.join(outDir, "content.js");
        // Bundle content as a single classic IIFE for MV3 content_scripts.
        await build({
          entryPoints: [path.resolve(__dirname, "src/content.js")],
          bundle: true,
          format: "iife",
          platform: "browser",
          target: ["chrome110"],
          outfile: contentEntry,
          allowOverwrite: true,
          alias: {
            "@veiltext/core": path.resolve(root, "packages/core"),
            "@veiltext/ui": path.resolve(root, "packages/ui"),
          },
          loader: {
            ".wasm": "file",
            ".css": "empty",
          },
          define: {
            "process.env.NODE_ENV": '"production"',
          },
          // Stub Node built-ins so browser bundle does not resolve node:fs.
          plugins: [
            {
              name: "stub-node-builtins",
              setup(b) {
                b.onResolve({ filter: /^node:/ }, (args) => ({
                  path: args.path,
                  namespace: "stub-node",
                }));
                b.onLoad({ filter: /.*/, namespace: "stub-node" }, () => ({
                  contents: "export default {}; export const readFile = async () => { throw new Error('fs unavailable'); };",
                  loader: "js",
                }));
              },
            },
          ],
        });
      },
    },
  ],
});
