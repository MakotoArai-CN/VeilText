import { c as createApp } from './chunks/createApp--aPlCTT5.js';
import { a as api } from './chunks/browser-api-BevTrPU0.js';

const root = document.getElementById("app");

function showFatal(err) {
  const msg = String(err?.stack || err?.message || err);
  root.innerHTML = "";
  const box = document.createElement("div");
  box.style.cssText =
    "padding:16px;font:13px/1.45 system-ui,sans-serif;color:#b91c1c;white-space:pre-wrap;word-break:break-word";
  box.textContent = "VeilText 启动失败\n\n" + msg;
  root.appendChild(box);
  console.error("[VeilText popup]", err);
}

root.replaceChildren();

// Ensure shell attrs before CSS applies (build inject may race)
try {
  document.documentElement.classList.add("vt-ext-shell");
  document.documentElement.dataset.vtMode = "popup";
  document.body?.classList?.add("vt-ext-shell");
} catch {
  /* ignore */
}

createApp(root, {
  mode: "popup",
  wasmUrl: api.runtime.getURL("wasm/veiltext-core.wasm"),
})
  .catch(showFatal);

window.addEventListener("unhandledrejection", (e) => {
  if (root && !root.querySelector(".vt-popup, .vt-float")) showFatal(e.reason);
});
