# VeilText Web

Primary frontend: apps/web (Bun + Vite + VanJS + shared CSS tokens).

Commands from repo root:

- bun install
- bun run build:wasm
- bun run dev:web
- bun run build:web  (outputs web/dist)

Uses packages/core WASM bindings (ABI v3) for encrypt/decrypt/pipeline/smartDecode.

Legacy static files (veiltext.js, index.html) remain for zig build wasm demos.
