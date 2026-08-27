(() => {
  var __defProp = Object.defineProperty;
  var __getOwnPropNames = Object.getOwnPropertyNames;
  var __esm = (fn, res) => function __init() {
    return fn && (res = (0, fn[__getOwnPropNames(fn)[0]])(fn = 0)), res;
  };
  var __export = (target, all) => {
    for (var name in all)
      __defProp(target, name, { get: all[name], enumerable: true });
  };

  // stub-node:node:fs/promises
  var promises_exports = {};
  __export(promises_exports, {
    default: () => promises_default,
    readFile: () => readFile
  });
  var promises_default, readFile;
  var init_promises = __esm({
    "stub-node:node:fs/promises"() {
      promises_default = {};
      readFile = async () => {
        throw new Error("fs unavailable");
      };
    }
  });

  // ../../packages/core/veiltext.js
  var import_meta = {};
  var ALGOS = Object.freeze({
    base16: { id: 0, kind: "codec" },
    base32: { id: 1, kind: "codec" },
    base58: { id: 2, kind: "codec" },
    base64: { id: 3, kind: "codec" },
    base85: { id: 4, kind: "codec" },
    base64url: { id: 5, kind: "codec" },
    base45: { id: 6, kind: "codec" },
    base62: { id: 7, kind: "codec" },
    sm4_cbc: { id: 10, kind: "keyed" },
    zuc: { id: 11, kind: "keyed" },
    aes_128_gcm: { id: 12, kind: "keyed" },
    aes_256_gcm: { id: 13, kind: "keyed" },
    chacha20_poly1305: { id: 14, kind: "keyed" },
    xchacha20_poly1305: { id: 15, kind: "keyed" },
    xsalsa20_poly1305: { id: 16, kind: "keyed" },
    aes_256_cbc: { id: 17, kind: "keyed" },
    sha1: { id: 19, kind: "hash" },
    sha256: { id: 20, kind: "hash" },
    sha512: { id: 21, kind: "hash" },
    blake3: { id: 22, kind: "hash" },
    md5: { id: 23, kind: "hash" },
    sha384: { id: 24, kind: "hash" },
    sha3_256: { id: 25, kind: "hash" },
    sha3_512: { id: 26, kind: "hash" },
    blake2b_256: { id: 27, kind: "hash" },
    sm3: { id: 28, kind: "hash" },
    rot13: { id: 30, kind: "codec" },
    url_encode: { id: 31, kind: "codec" },
    xor: { id: 32, kind: "keyed" },
    emoji_text: { id: 33, kind: "codec" },
    ecoji: { id: 34, kind: "codec" },
    rot47: { id: 35, kind: "codec" },
    rot5: { id: 36, kind: "codec" },
    quoted_printable: { id: 37, kind: "codec" },
    uuencode: { id: 38, kind: "codec" },
    zlib_base64: { id: 39, kind: "codec" },
    morse: { id: 50, kind: "codec" },
    atbash: { id: 51, kind: "codec" },
    bacon: { id: 52, kind: "codec" },
    vigenere: { id: 53, kind: "keyed" },
    keyboard_shift: { id: 54, kind: "codec" },
    rail_fence: { id: 55, kind: "keyed" },
    zero_width: { id: 56, kind: "codec" },
    reverse: { id: 57, kind: "codec" },
    js_hex_escape: { id: 40, kind: "codec" },
    js_unicode_escape: { id: 41, kind: "codec" },
    js_binary_string: { id: 42, kind: "codec" },
    js_jjencode: { id: 43, kind: "codec" },
    js_aaencode: { id: 44, kind: "codec" },
    js_jsfuck: { id: 45, kind: "codec" },
    js_eval_wrap: { id: 46, kind: "codec" },
    js_constructor_wrap: { id: 47, kind: "codec" },
    js_base36_tostring: { id: 48, kind: "codec" },
    bf_text: { id: 60, kind: "codec" },
    bf_emoji: { id: 61, kind: "codec" }
  });
  var ERROR_MESSAGES = {
    0: "ok",
    1: "invalid input pointer",
    2: "unknown algorithm id",
    3: "invalid mode",
    4: "transform failed (malformed input?)",
    5: "out of memory",
    6: "missing key"
  };
  var VeilTextError = class extends Error {
    constructor(code, hint) {
      super(`VeilText[${code}]: ${ERROR_MESSAGES[code] || "unknown"}${hint ? " (" + hint + ")" : ""}`);
      this.name = "VeilTextError";
      this.code = code;
    }
  };
  async function load(source) {
    const bytes = await resolveBytes(source);
    const { instance } = await WebAssembly.instantiate(bytes, {});
    const vt = new VeilText(instance);
    vt.seedFromHost();
    return vt;
  }
  async function resolveBytes(source) {
    if (source instanceof ArrayBuffer || ArrayBuffer.isView(source)) return source;
    if (source && typeof source.then === "function") source = await source;
    if (typeof Response !== "undefined" && source instanceof Response) return source.arrayBuffer();
    if (typeof source === "string" || source instanceof URL) {
      const isNode = typeof process !== "undefined" && process.versions && process.versions.node;
      const s = String(source);
      const isUrl = /^[a-z][a-z0-9+.-]*:/i.test(s) || s.startsWith("blob:") || s.startsWith("data:");
      if (!isNode || isUrl || typeof fetch === "function" && (s.startsWith("/") || s.startsWith("./") || s.startsWith("../") || s.includes("://"))) {
        try {
          const href = isUrl || !isNode ? s : new URL(s, import_meta.url).href;
          if (isNode && !isUrl) {
            const fs = await Promise.resolve().then(() => (init_promises(), promises_exports));
            const buf = await fs.readFile(s);
            return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
          }
          const r2 = await fetch(isUrl ? s : s);
          if (!r2.ok) throw new Error("fetch " + s + " -> " + r2.status);
          return r2.arrayBuffer();
        } catch (e) {
          if (isNode) {
            const fs = await Promise.resolve().then(() => (init_promises(), promises_exports));
            const buf = await fs.readFile(s);
            return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
          }
          throw e;
        }
      }
      if (isNode) {
        const fs = await Promise.resolve().then(() => (init_promises(), promises_exports));
        const buf = await fs.readFile(s);
        return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
      }
      const r = await fetch(s);
      if (!r.ok) throw new Error("fetch " + s + " -> " + r.status);
      return r.arrayBuffer();
    }
    throw new TypeError("load(): unsupported source");
  }
  var VeilText = class {
    constructor(instance) {
      this._exp = instance.exports;
      this._mem = instance.exports.memory;
      this._enc = new TextEncoder();
      this._dec = new TextDecoder("utf-8", { fatal: false });
      const abi = this._exp.veiltext_wasm_abi_version();
      if (abi < 2 || abi > 3) throw new Error(`VeilText wasm ABI v${abi} not supported`);
      this.abiVersion = abi;
    }
    seedFromHost(bytes = 64) {
      if (typeof this._exp.veiltext_seed_random !== "function") return;
      const buf = new Uint8Array(bytes);
      if (globalThis.crypto && crypto.getRandomValues) crypto.getRandomValues(buf);
      else for (let i = 0; i < buf.length; i++) buf[i] = Math.random() * 256 | 0;
      const ptr = this._exp.veiltext_alloc(buf.length);
      if (!ptr) return;
      new Uint8Array(this._mem.buffer, ptr, buf.length).set(buf);
      this._exp.veiltext_seed_random(ptr, buf.length);
      this._exp.veiltext_free(ptr, buf.length);
    }
    supportedAlgorithms() {
      const ptr = this._exp.veiltext_supported_algorithms_ptr();
      const len = this._exp.veiltext_supported_algorithms_len();
      return this._dec.decode(new Uint8Array(this._mem.buffer, ptr, len));
    }
    listAlgorithms() {
      return Object.keys(ALGOS);
    }
    encode(algo, input, opts = {}) {
      return this._call(algo, 0, input, "encode", opts.key);
    }
    decode(algo, input, opts = {}) {
      return this._call(algo, 1, input, "decode", opts.key);
    }
    hash(algo, input) {
      return this._call(algo, 0, input, "hash");
    }
    decodeBytes(algo, input, opts = {}) {
      return this._callBytes(algo, 1, input, "decode", opts.key);
    }
    smartDecode(input, opts = {}) {
      const key = opts.key || "";
      const maxDepth = opts.maxDepth == null ? 8 : opts.maxDepth;
      const written = this._writeInput(input);
      const keyBuf = key ? this._writeInput(key) : { ptr: 0, len: 0 };
      let plaintext = "";
      let meta = { description: "", attempts: 0, still_encoded: false, steps: [] };
      try {
        if (typeof this._exp.veiltext_smart_decode !== "function") throw new Error("smart_decode needs ABI v3+");
        const ok = this._exp.veiltext_smart_decode(written.ptr, written.len, keyBuf.ptr, keyBuf.len, maxDepth);
        if (ok !== 1) throw new VeilTextError(this._exp.veiltext_last_error(), "smart_decode");
        const outPtr = this._exp.veiltext_result_ptr();
        const outLen = this._exp.veiltext_result_len();
        plaintext = !outLen || !outPtr ? "" : this._dec.decode(new Uint8Array(this._mem.buffer, outPtr, outLen));
        if (typeof this._exp.veiltext_meta_ptr === "function") {
          const mPtr = this._exp.veiltext_meta_ptr();
          const mLen = this._exp.veiltext_meta_len();
          if (mPtr && mLen) {
            const raw = this._dec.decode(new Uint8Array(this._mem.buffer, mPtr, mLen));
            try {
              meta = JSON.parse(raw);
            } catch (e) {
              meta.description = raw;
            }
          }
        }
      } finally {
        this._exp.veiltext_clear_result();
        if (written.len > 0) this._exp.veiltext_free(written.ptr, written.len);
        if (keyBuf.len > 0) this._exp.veiltext_free(keyBuf.ptr, keyBuf.len);
      }
      return Object.assign({ plaintext }, meta);
    }
    pipeline(steps, input, direction) {
      direction = direction || "encode";
      let cur = typeof input === "string" ? this._enc.encode(input) : input instanceof Uint8Array ? input : new Uint8Array(input || []);
      const list = direction === "decode" ? steps.slice().reverse() : steps;
      for (const step of list) {
        const name = typeof step === "string" ? step : step.type;
        const key = typeof step === "object" ? step.key : void 0;
        cur = direction === "encode" ? this._callBytes(name, 0, cur, "encode", key) : this._callBytes(name, 1, cur, "decode", key);
      }
      return this._dec.decode(cur);
    }
    _resolveAlgo(algo, op) {
      if (typeof algo === "number") return algo;
      const meta = ALGOS[algo];
      if (!meta) throw new TypeError("unknown algorithm '" + algo + "'");
      if (op === "hash" && meta.kind !== "hash") throw new TypeError("'" + algo + "' is not a hash");
      return meta.id;
    }
    _writeInput(input) {
      const bytes = typeof input === "string" ? this._enc.encode(input) : input instanceof Uint8Array ? input : new Uint8Array(input || []);
      if (!bytes.length) return { ptr: 0, len: 0 };
      const ptr = this._exp.veiltext_alloc(bytes.length);
      if (!ptr) throw new VeilTextError(5, "alloc failed");
      new Uint8Array(this._mem.buffer, ptr, bytes.length).set(bytes);
      return { ptr, len: bytes.length };
    }
    _call(algo, mode, input, op, key) {
      return this._dec.decode(this._callBytes(algo, mode, input, op, key));
    }
    _callBytes(algoName, mode, input, op, key) {
      op = op || "transform";
      const algoId = this._resolveAlgo(algoName, op);
      const written = this._writeInput(input);
      const keyBuf = !key ? { ptr: 0, len: 0 } : this._writeInput(key);
      let outCopy;
      try {
        if (keyBuf.len > 0) this.seedFromHost(32);
        const ok = typeof this._exp.veiltext_transform_keyed === "function" ? this._exp.veiltext_transform_keyed(algoId, mode, written.ptr, written.len, keyBuf.ptr, keyBuf.len) : this._exp.veiltext_transform(algoId, mode, written.ptr, written.len);
        if (ok !== 1) throw new VeilTextError(this._exp.veiltext_last_error(), op + " " + algoName);
        const outPtr = this._exp.veiltext_result_ptr();
        const outLen = this._exp.veiltext_result_len();
        outCopy = new Uint8Array(outLen);
        if (outLen) outCopy.set(new Uint8Array(this._mem.buffer, outPtr, outLen));
      } finally {
        this._exp.veiltext_clear_result();
        if (written.len) this._exp.veiltext_free(written.ptr, written.len);
        if (keyBuf.len) this._exp.veiltext_free(keyBuf.ptr, keyBuf.len);
      }
      return outCopy;
    }
  };

  // src/browser-api.js
  var api = typeof globalThis.browser !== "undefined" ? globalThis.browser : typeof globalThis.chrome !== "undefined" ? globalThis.chrome : null;
  if (!api) {
    console.warn("[VeilText] No WebExtensions API (browser/chrome) found");
  }
  var browser_api_default = api;

  // src/content.js
  var floatHost = null;
  var vtPromise = null;
  function getVt() {
    if (!vtPromise) {
      const url = browser_api_default.runtime.getURL("wasm/veiltext-core.wasm");
      vtPromise = load(url);
    }
    return vtPromise;
  }
  function selectedText() {
    try {
      return window.getSelection && String(window.getSelection()) || "";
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
      const data = await browser_api_default.storage.local.get([
        "vt_pref_algo",
        "vt_pref_key",
        "vt_pref_pipeline"
      ]);
      return {
        algo: data.vt_pref_algo || "base64",
        key: data.vt_pref_key || "",
        pipeline: Array.isArray(data.vt_pref_pipeline) ? data.vt_pref_pipeline : []
      };
    } catch {
      return { algo: "base64", key: "", pipeline: [] };
    }
  }
  function needsKeyName(algo) {
    const k = String(algo || "");
    return k.includes("aes") || k.includes("chacha") || k.includes("xsalsa") || k.includes("sm4") || k === "zuc" || k === "sm2" || k === "xor" || k === "vigenere" || k === "rail_fence";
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
      whiteSpace: "pre-wrap"
    });
    document.documentElement.appendChild(el);
    setTimeout(() => el.remove(), 2400);
  }
  function ensureFloat(text = "") {
    if (floatHost) {
      floatHost.style.display = "block";
      const iframe2 = floatHost.querySelector("iframe");
      if (iframe2) {
        const q2 = text ? `?text=${encodeURIComponent(text)}` : "";
        if (text) iframe2.src = browser_api_default.runtime.getURL(`panel.html${q2}`);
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
      background: "var(--vt-float-bg, #ffffff)"
    });
    const iframe = document.createElement("iframe");
    const q = text ? `?text=${encodeURIComponent(text)}` : "";
    iframe.src = browser_api_default.runtime.getURL(`panel.html${q}`);
    iframe.allow = "clipboard-read; clipboard-write";
    iframe.setAttribute("scrolling", "no");
    Object.assign(iframe.style, {
      display: "block",
      width: "100%",
      height: "100%",
      border: "0",
      background: "transparent"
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
      toast("\u6D6E\u7A97\u5DF2\u5173\u95ED");
      return;
    }
    ensureFloat(text);
    toast("\u6D6E\u7A97\u5DF2\u6253\u5F00 \xB7 \u2318/Ctrl+Shift+V");
  }
  window.addEventListener("message", (ev) => {
    if (ev?.data?.type === "vt-close-float") hideFloat();
  });
  async function encryptText(input) {
    const prefs = await loadPrefs();
    const vt = await getVt();
    const steps = (prefs.pipeline.length ? prefs.pipeline : [prefs.algo]).map(
      (type) => needsKeyName(type) ? { type, key: prefs.key } : { type }
    );
    if (steps.some((s) => needsKeyName(s.type) && !prefs.key)) {
      throw new Error(`\u7B97\u6CD5 ${steps.find((s) => needsKeyName(s.type)).type} \u9700\u8981\u5BC6\u94A5\uFF08\u8BF7\u5728\u5F39\u7A97\u91CC\u586B\u5199\u5E76\u4FDD\u5B58\uFF09`);
    }
    return {
      out: vt.pipeline(steps, input, "encode"),
      desc: steps.map((s) => s.type).join(" \u2192 ")
    };
  }
  async function smartText(input, key) {
    const prefs = await loadPrefs();
    const vt = await getVt();
    const r = vt.smartDecode(input, { key: key || prefs.key || "", maxDepth: 8 });
    return r;
  }
  async function handleAction(action, text) {
    const input = text && String(text).trim() || selectedText().trim() || (await clipboardText()).trim();
    if (action === "float" || action === "toggle-float") {
      toggleFloat(input);
      return { ok: true };
    }
    if (action === "hide-float") {
      hideFloat();
      return { ok: true };
    }
    if (!input) {
      toast("\u6CA1\u6709\u53EF\u5904\u7406\u7684\u6587\u672C\n\u8BF7\u5148\u9009\u4E2D\uFF0C\u6216\u590D\u5236\u5230\u526A\u8D34\u677F", false);
      return { ok: false, error: "empty" };
    }
    try {
      if (action === "encrypt") {
        const { out, desc } = await encryptText(input);
        const copied = await writeClipboard(out);
        toast(copied ? `\u5DF2\u52A0\u5BC6\u5E76\u590D\u5236
${desc}` : `\u5DF2\u52A0\u5BC6\uFF08\u590D\u5236\u5931\u8D25\uFF09
${desc}`);
        return { ok: true, out, desc };
      }
      if (action === "smart" || action === "decrypt") {
        const r = await smartText(input);
        const copied = await writeClipboard(r.plaintext);
        const steps = Array.isArray(r.steps) ? r.steps.join(" \u2192 ") : "";
        toast(
          (r.still_encoded ? "\u90E8\u5206\u667A\u80FD\u89E3\u5BC6" : "\u667A\u80FD\u89E3\u5BC6\u5B8C\u6210") + (copied ? " \xB7 \u5DF2\u590D\u5236" : "") + (steps ? `
${steps}` : ""),
          !r.still_encoded
        );
        return { ok: true, out: r.plaintext, steps: r.steps, still: r.still_encoded };
      }
      if (action === "decode") {
        const prefs = await loadPrefs();
        const vt = await getVt();
        const steps = (prefs.pipeline.length ? prefs.pipeline : [prefs.algo]).map(
          (type) => needsKeyName(type) ? { type, key: prefs.key } : { type }
        );
        const out = vt.pipeline(steps, input, "decode");
        await writeClipboard(out);
        toast("\u5DF2\u6309\u7BA1\u7EBF\u89E3\u5BC6\u5E76\u590D\u5236");
        return { ok: true, out };
      }
      toast(`\u672A\u77E5\u64CD\u4F5C: ${action}`, false);
      return { ok: false, error: "unknown" };
    } catch (e) {
      toast(String(e?.message || e), false);
      return { ok: false, error: String(e?.message || e) };
    }
  }
  browser_api_default.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
    if (!msg || msg.type !== "vt-action") return;
    handleAction(msg.action, msg.text || "").then((r) => sendResponse(r || { ok: true })).catch((e) => sendResponse({ ok: false, error: String(e?.message || e) }));
    return true;
  });
})();
