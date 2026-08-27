import { load } from "@veiltext/core";
import browser from "./browser-api.js";

let floatHost = null;
let vtPromise = null;

function getVt() {
  if (!vtPromise) {
    const url = browser.runtime.getURL("wasm/veiltext-core.wasm");
    vtPromise = load(url);
  }
  return vtPromise;
}

function selectedText() {
  try {
    return (window.getSelection && String(window.getSelection())) || "";
  } catch {
    return "";
  }
}

async function clipboardText() {
  try {
    return await navigator.clipboard.readText();
  } catch {
    return "";
  }
}

async function writeClipboard(text) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch {
    return false;
  }
}

async function loadPrefs() {
  try {
    const data = await browser.storage.local.get([
      "vt_pref_algo",
      "vt_pref_key",
      "vt_pref_pipeline",
    ]);
    return {
      algo: data.vt_pref_algo || "base64",
      key: data.vt_pref_key || "",
      pipeline: Array.isArray(data.vt_pref_pipeline) ? data.vt_pref_pipeline : [],
    };
  } catch {
    return { algo: "base64", key: "", pipeline: [] };
  }
}

function needsKeyName(algo) {
  const k = String(algo || "");
  return (
    k.includes("aes") ||
    k.includes("chacha") ||
    k.includes("xsalsa") ||
    k.includes("sm4") ||
    k === "zuc" ||
    k === "sm2" ||
    k === "xor" ||
    k === "vigenere" ||
    k === "rail_fence"
  );
}

function toast(msg, ok = true) {
  const el = document.createElement("div");
  el.className = "vt-page-toast";
  el.textContent = msg;
  Object.assign(el.style, {
    position: "fixed",
    right: "16px",
    bottom: "16px",
    zIndex: "2147483646",
    maxWidth: "min(360px, 90vw)",
    padding: "10px 14px",
    borderRadius: "12px",
    background: ok ? "rgba(20,143,136,.95)" : "rgba(239,68,68,.95)",
    color: "#fff",
    font: "600 13px/1.4 system-ui,sans-serif",
    boxShadow: "0 10px 30px rgba(0,0,0,.2)",
    whiteSpace: "pre-wrap",
  });
  document.documentElement.appendChild(el);
  setTimeout(() => el.remove(), 2400);
}

function ensureFloat(text = "") {
  if (floatHost) {
    floatHost.style.display = "block";
    const iframe = floatHost.querySelector("iframe");
    if (iframe) {
      const q = text ? `?text=${encodeURIComponent(text)}` : "";
      // Only reload when providing new text to avoid wiping user edits on toggle.
      if (text) iframe.src = browser.runtime.getURL(`panel.html${q}`);
    }
    return;
  }
  floatHost = document.createElement("div");
  floatHost.id = "veiltext-float-host";
  Object.assign(floatHost.style, {
    position: "fixed",
    top: "72px",
    right: "18px",
    // Outer chrome owns size/clip; panel UI fills this box 100%
    width: "min(440px, 94vw)",
    height: "min(720px, 86vh)",
    zIndex: "2147483645",
    borderRadius: "18px",
    overflow: "hidden",
    boxShadow: "0 20px 60px rgba(0,0,0,.25)",
    border: "1px solid rgba(54,193,183,.35)",
    background: "var(--vt-float-bg, #ffffff)",
  });
  const iframe = document.createElement("iframe");
  const q = text ? `?text=${encodeURIComponent(text)}` : "";
  iframe.src = browser.runtime.getURL(`panel.html${q}`);
  iframe.allow = "clipboard-read; clipboard-write";
  iframe.setAttribute("scrolling", "no");
  Object.assign(iframe.style, {
    display: "block",
    width: "100%",
    height: "100%",
    border: "0",
    background: "transparent",
  });
  floatHost.appendChild(iframe);
  document.documentElement.appendChild(floatHost);
}

function hideFloat() {
  if (floatHost) floatHost.style.display = "none";
}

function toggleFloat(text = "") {
  if (floatHost && floatHost.style.display !== "none") {
    hideFloat();
    toast("浮窗已关闭");
    return;
  }
  ensureFloat(text);
  toast("浮窗已打开 · ⌘/Ctrl+Shift+V");
}

window.addEventListener("message", (ev) => {
  if (ev?.data?.type === "vt-close-float") hideFloat();
});

async function encryptText(input) {
  const prefs = await loadPrefs();
  const vt = await getVt();
  const steps = (prefs.pipeline.length ? prefs.pipeline : [prefs.algo]).map((type) =>
    needsKeyName(type) ? { type, key: prefs.key } : { type },
  );
  if (steps.some((s) => needsKeyName(s.type) && !prefs.key)) {
    throw new Error(`算法 ${steps.find((s) => needsKeyName(s.type)).type} 需要密钥（请在弹窗里填写并保存）`);
  }
  return {
    out: vt.pipeline(steps, input, "encode"),
    desc: steps.map((s) => s.type).join(" → "),
  };
}

async function smartText(input, key) {
  const prefs = await loadPrefs();
  const vt = await getVt();
  const r = vt.smartDecode(input, { key: key || prefs.key || "", maxDepth: 8 });
  return r;
}

async function handleAction(action, text) {
  const input = (text && String(text).trim()) || selectedText().trim() || (await clipboardText()).trim();

  if (action === "float" || action === "toggle-float") {
    toggleFloat(input);
    return { ok: true };
  }
  if (action === "hide-float") {
    hideFloat();
    return { ok: true };
  }

  if (!input) {
    toast("没有可处理的文本\n请先选中，或复制到剪贴板", false);
    return { ok: false, error: "empty" };
  }

  try {
    if (action === "encrypt") {
      const { out, desc } = await encryptText(input);
      const copied = await writeClipboard(out);
      toast(copied ? `已加密并复制\n${desc}` : `已加密（复制失败）\n${desc}`);
      return { ok: true, out, desc };
    }

    if (action === "smart" || action === "decrypt") {
      const r = await smartText(input);
      const copied = await writeClipboard(r.plaintext);
      const steps = Array.isArray(r.steps) ? r.steps.join(" → ") : "";
      toast(
        (r.still_encoded ? "部分智能解密" : "智能解密完成") +
          (copied ? " · 已复制" : "") +
          (steps ? `\n${steps}` : ""),
        !r.still_encoded,
      );
      return { ok: true, out: r.plaintext, steps: r.steps, still: r.still_encoded };
    }

    if (action === "decode") {
      // explicit pipeline reverse using prefs
      const prefs = await loadPrefs();
      const vt = await getVt();
      const steps = (prefs.pipeline.length ? prefs.pipeline : [prefs.algo]).map((type) =>
        needsKeyName(type) ? { type, key: prefs.key } : { type },
      );
      const out = vt.pipeline(steps, input, "decode");
      await writeClipboard(out);
      toast("已按管线解密并复制");
      return { ok: true, out };
    }

    toast(`未知操作: ${action}`, false);
    return { ok: false, error: "unknown" };
  } catch (e) {
    toast(String(e?.message || e), false);
    return { ok: false, error: String(e?.message || e) };
  }
}

browser.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
  if (!msg || msg.type !== "vt-action") return;
  handleAction(msg.action, msg.text || "")
    .then((r) => sendResponse(r || { ok: true }))
    .catch((e) => sendResponse({ ok: false, error: String(e?.message || e) }));
  return true;
});
