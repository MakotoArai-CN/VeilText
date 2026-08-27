import "@veiltext/ui/app.css";
import { createApp } from "@veiltext/ui/createApp.js";

const root = document.getElementById("app");
root.textContent = "Loading WASM…";

createApp(root, {
  mode: "web",
  wasmUrl: new URL("../../../packages/core/wasm/veiltext-core.wasm", import.meta.url).href,
}).catch((err) => {
  root.textContent = "Failed to load: " + (err?.message || err);
  console.error(err);
});
