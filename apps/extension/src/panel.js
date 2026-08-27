import "@veiltext/ui/app.css";
import { createApp } from "@veiltext/ui/createApp.js";
import browser from "./browser-api.js";

const root = document.getElementById("app");
const params = new URLSearchParams(location.search);
const initial = params.get("text") || "";
root.replaceChildren();

try {
  document.documentElement.classList.add("vt-ext-shell");
  document.documentElement.dataset.vtMode = "float";
  document.body?.classList?.add("vt-ext-shell");
} catch {
  /* ignore */
}

createApp(root, {
  mode: "float",
  wasmUrl: browser.runtime.getURL("wasm/veiltext-core.wasm"),
  onClose: () => {
    window.parent?.postMessage({ type: "vt-close-float" }, "*");
  },
})
  .then((api) => {
    if (initial) {
      api.setInput(initial);
      api.runSmart();
    }
  })
  .catch((err) => {
    const msg = String(err?.stack || err?.message || err);
    root.innerHTML = `<div style="padding:16px;font:13px/1.45 system-ui;color:#b91c1c;white-space:pre-wrap">${msg}</div>`;
    console.error("[VeilText panel]", err);
  });
