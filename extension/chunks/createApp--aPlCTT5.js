// This file consistently uses `let` keyword instead of `const` for reducing the bundle size.

// Global variables - aliasing some builtin symbols to reduce the bundle size.
let protoOf = Object.getPrototypeOf;
let changedStates, derivedStates, curDeps, curNewDerives, alwaysConnectedDom = {isConnected: 1};
let gcCycleInMs = 1000, statesToGc, propSetterCache = {};
let objProto = protoOf(alwaysConnectedDom), funcProto = protoOf(protoOf), _undefined;

let addAndScheduleOnFirst = (set, s, f, waitMs) =>
  (set ?? (waitMs ? setTimeout(f, waitMs) : queueMicrotask(f), new Set)).add(s);

let runAndCaptureDeps = (f, deps, arg) => {
  let prevDeps = curDeps;
  curDeps = deps;
  try {
    return f(arg)
  } catch (e) {
    console.error(e);
    return arg
  } finally {
    curDeps = prevDeps;
  }
};

let keepConnected = l => l.filter(b => b._dom?.isConnected);

let addStatesToGc = d => statesToGc = addAndScheduleOnFirst(statesToGc, d, () => {
  for (let s of statesToGc)
    s._bindings = keepConnected(s._bindings),
    s._listeners = keepConnected(s._listeners);
  statesToGc = _undefined;
}, gcCycleInMs);

let stateProto = {
  get val() {
    curDeps?._getters?.add(this);
    return this.rawVal
  },

  get oldVal() {
    curDeps?._getters?.add(this);
    return this._oldVal
  },

  set val(v) {
    curDeps?._setters?.add(this);
    if (v !== this.rawVal) {
      this.rawVal = v;
      this._bindings.length + this._listeners.length ?
        (derivedStates?.add(this), changedStates = addAndScheduleOnFirst(changedStates, this, updateDoms)) :
        this._oldVal = v;
    }
  },
};

let state = initVal => ({
  __proto__: stateProto,
  rawVal: initVal,
  _oldVal: initVal,
  _bindings: [],
  _listeners: [],
});

let bind = (f, dom) => {
  let deps = {_getters: new Set, _setters: new Set}, binding = {f}, prevNewDerives = curNewDerives;
  curNewDerives = [];
  let newDom = runAndCaptureDeps(f, deps, dom);
  newDom = (newDom ?? document).nodeType ? newDom : new Text(newDom);
  for (let d of deps._getters)
    deps._setters.has(d) || (addStatesToGc(d), d._bindings.push(binding));
  for (let l of curNewDerives) l._dom = newDom;
  curNewDerives = prevNewDerives;
  return binding._dom = newDom
};

let derive = (f, s = state(), dom) => {
  let deps = {_getters: new Set, _setters: new Set}, listener = {f, s};
  listener._dom = dom ?? curNewDerives?.push(listener) ?? alwaysConnectedDom;
  s.val = runAndCaptureDeps(f, deps, s.rawVal);
  for (let d of deps._getters)
    deps._setters.has(d) || (addStatesToGc(d), d._listeners.push(listener));
  return s
};

let add = (dom, ...children) => {
  for (let c of children.flat(Infinity)) {
    let protoOfC = protoOf(c ?? 0);
    let child = protoOfC === stateProto ? bind(() => c.val) :
      protoOfC === funcProto ? bind(c) : c;
    child != _undefined && dom.append(child);
  }
  return dom
};

let tag = (ns, name, ...args) => {
  let [{is, ...props}, ...children] = protoOf(args[0] ?? 0) === objProto ? args : [{}, ...args];
  let dom = ns ? document.createElementNS(ns, name, {is}) : document.createElement(name, {is});
  for (let [k, v] of Object.entries(props)) {
    let getPropDescriptor = proto => proto &&
      (Object.getOwnPropertyDescriptor(proto, k) ?? getPropDescriptor(protoOf(proto)));
    let propSetter = !ns && !is && !name.includes("-") ?
      propSetterCache[name + "," + k] ??= getPropDescriptor(protoOf(dom))?.set ?? 0 :
      getPropDescriptor(protoOf(dom))?.set;
    let isEvent = k.startsWith("on");
    let setter = isEvent ?
      (v, oldV) => {
        let event = k.slice(2);
        dom.removeEventListener(event, oldV);
        dom.addEventListener(event, v);
      } :
      propSetter ? propSetter.bind(dom) : dom.setAttribute.bind(dom, k);
    let protoOfV = protoOf(v ?? 0);
    isEvent || protoOfV === funcProto && (v = derive(v), protoOfV = stateProto);
    protoOfV === stateProto ? bind(() => (setter(v.val, v._oldVal), dom)) : setter(v);
  }
  return add(dom, children)
};

let handler = ns => ({get: (_, name) => tag.bind(_undefined, ns, name)});

let update = (dom, newDom) => newDom ? newDom !== dom && dom.replaceWith(newDom) : dom.remove();

let updateDoms = () => {
  let iterationsLeft = 100, derivedStatesArray = [...changedStates].filter(s => s.rawVal !== s._oldVal);
  do {
    derivedStates = new Set;
    for (let l of new Set(derivedStatesArray.flatMap(s => s._listeners = keepConnected(s._listeners))))
      derive(l.f, l.s, l._dom), l._dom = _undefined;
  } while (--iterationsLeft && (derivedStatesArray = [...derivedStates]).length)
  let changedStatesArray = [...changedStates].filter(s => s.rawVal !== s._oldVal);
  changedStates = _undefined;
  for (let b of new Set(changedStatesArray.flatMap(s => s._bindings = keepConnected(s._bindings))))
    update(b._dom, bind(b.f, b._dom)), b._dom = _undefined;
  for (let s of changedStatesArray) s._oldVal = s.rawVal;
};

const van = {
  tags: new Proxy(ns => new Proxy(tag, handler(ns)), handler()),
  hydrate: (dom, f) => update(dom, bind(f, dom)),
  add, state, derive,
};

const scriptRel = 'modulepreload';const assetsURL = function(dep) { return "/"+dep };const seen = {};const __vitePreload = function preload(baseModule, deps, importerUrl) {
  let promise = Promise.resolve();
  if (true               && deps && deps.length > 0) {
    let allSettled2 = function(promises) {
      return Promise.all(
        promises.map(
          (p) => Promise.resolve(p).then(
            (value) => ({ status: "fulfilled", value }),
            (reason) => ({ status: "rejected", reason })
          )
        )
      );
    };
    document.getElementsByTagName("link");
    const cspNonceMeta = document.querySelector(
      "meta[property=csp-nonce]"
    );
    const cspNonce = cspNonceMeta?.nonce || cspNonceMeta?.getAttribute("nonce");
    promise = allSettled2(
      deps.map((dep) => {
        dep = assetsURL(dep);
        if (dep in seen) return;
        seen[dep] = true;
        const isCss = dep.endsWith(".css");
        const cssSelector = isCss ? '[rel="stylesheet"]' : "";
        if (document.querySelector(`link[href="${dep}"]${cssSelector}`)) {
          return;
        }
        const link = document.createElement("link");
        link.rel = isCss ? "stylesheet" : scriptRel;
        if (!isCss) {
          link.as = "script";
        }
        link.crossOrigin = "";
        link.href = dep;
        if (cspNonce) {
          link.setAttribute("nonce", cspNonce);
        }
        document.head.appendChild(link);
        if (isCss) {
          return new Promise((res, rej) => {
            link.addEventListener("load", res);
            link.addEventListener(
              "error",
              () => rej(new Error(`Unable to preload CSS for ${dep}`))
            );
          });
        }
      })
    );
  }
  function handlePreloadError(err) {
    const e = new Event("vite:preloadError", {
      cancelable: true
    });
    e.payload = err;
    window.dispatchEvent(e);
    if (!e.defaultPrevented) {
      throw err;
    }
  }
  return promise.then((res) => {
    for (const item of res || []) {
      if (item.status !== "rejected") continue;
      handlePreloadError(item.reason);
    }
    return baseModule().catch(handlePreloadError);
  });
};

// ABI v3: keyed transforms + smart decode + host RNG seeding.

const ALGOS = Object.freeze({
  base16: { id: 0, kind: 'codec' },
  base32: { id: 1, kind: 'codec' },
  base58: { id: 2, kind: 'codec' },
  base64: { id: 3, kind: 'codec' },
  base85: { id: 4, kind: 'codec' },
  base64url: { id: 5, kind: 'codec' },
  base45: { id: 6, kind: 'codec' },
  base62: { id: 7, kind: 'codec' },
  sm4_cbc: { id: 10, kind: 'keyed' },
  zuc: { id: 11, kind: 'keyed' },
  aes_128_gcm: { id: 12, kind: 'keyed' },
  aes_256_gcm: { id: 13, kind: 'keyed' },
  chacha20_poly1305: { id: 14, kind: 'keyed' },
  xchacha20_poly1305: { id: 15, kind: 'keyed' },
  xsalsa20_poly1305: { id: 16, kind: 'keyed' },
  aes_256_cbc: { id: 17, kind: 'keyed' },
  sha1: { id: 19, kind: 'hash' },
  sha256: { id: 20, kind: 'hash' },
  sha512: { id: 21, kind: 'hash' },
  blake3: { id: 22, kind: 'hash' },
  md5: { id: 23, kind: 'hash' },
  sha384: { id: 24, kind: 'hash' },
  sha3_256: { id: 25, kind: 'hash' },
  sha3_512: { id: 26, kind: 'hash' },
  blake2b_256: { id: 27, kind: 'hash' },
  sm3: { id: 28, kind: 'hash' },
  rot13: { id: 30, kind: 'codec' },
  url_encode: { id: 31, kind: 'codec' },
  xor: { id: 32, kind: 'keyed' },
  emoji_text: { id: 33, kind: 'codec' },
  ecoji: { id: 34, kind: 'codec' },
  rot47: { id: 35, kind: 'codec' },
  rot5: { id: 36, kind: 'codec' },
  quoted_printable: { id: 37, kind: 'codec' },
  uuencode: { id: 38, kind: 'codec' },
  zlib_base64: { id: 39, kind: 'codec' },
  morse: { id: 50, kind: 'codec' },
  atbash: { id: 51, kind: 'codec' },
  bacon: { id: 52, kind: 'codec' },
  vigenere: { id: 53, kind: 'keyed' },
  keyboard_shift: { id: 54, kind: 'codec' },
  rail_fence: { id: 55, kind: 'keyed' },
  zero_width: { id: 56, kind: 'codec' },
  reverse: { id: 57, kind: 'codec' },
  js_hex_escape: { id: 40, kind: 'codec' },
  js_unicode_escape: { id: 41, kind: 'codec' },
  js_binary_string: { id: 42, kind: 'codec' },
  js_jjencode: { id: 43, kind: 'codec' },
  js_aaencode: { id: 44, kind: 'codec' },
  js_jsfuck: { id: 45, kind: 'codec' },
  js_eval_wrap: { id: 46, kind: 'codec' },
  js_constructor_wrap: { id: 47, kind: 'codec' },
  js_base36_tostring: { id: 48, kind: 'codec' },
  bf_text: { id: 60, kind: 'codec' },
  bf_emoji: { id: 61, kind: 'codec' },
});
const ERROR_MESSAGES = {
  0: 'ok', 1: 'invalid input pointer', 2: 'unknown algorithm id', 3: 'invalid mode',
  4: 'transform failed (malformed input?)', 5: 'out of memory', 6: 'missing key',
};

class VeilTextError extends Error {
  constructor(code, hint) {
    super(`VeilText[${code}]: ${ERROR_MESSAGES[code] || 'unknown'}${hint ? ' (' + hint + ')' : ''}`);
    this.name = 'VeilTextError';
    this.code = code;
  }
}

async function load(source) {
  const bytes = await resolveBytes(source);
  const { instance } = await WebAssembly.instantiate(bytes, {});
  const vt = new VeilText(instance);
  vt.seedFromHost();
  return vt;
}

async function resolveBytes(source) {
  if (source instanceof ArrayBuffer || ArrayBuffer.isView(source)) return source;
  if (source && typeof source.then === 'function') source = await source;
  if (typeof Response !== 'undefined' && source instanceof Response) return source.arrayBuffer();
  if (typeof source === 'string' || source instanceof URL) {
    // Browser/extension: fetch URL. Node: absolute file path via fs.
    const isNode = typeof process !== 'undefined' && process.versions && process.versions.node;
    const s = String(source);
    const isUrl = /^[a-z][a-z0-9+.-]*:/i.test(s) || s.startsWith('blob:') || s.startsWith('data:');
    if (!isNode || isUrl || (typeof fetch === 'function' && (s.startsWith('/') || s.startsWith('./') || s.startsWith('../') || s.includes('://')))) {
      try {
        const href = isUrl || !isNode ? s : new URL(s, import.meta.url).href;
        // In Node, relative paths without file:// can fail; prefer fs for non-URL paths.
        if (isNode && !isUrl) {
          const fs = await __vitePreload(() => import('./__vite-browser-external-DGN5jhtd.js'),true              ?[]:void 0);
          const buf = await fs.readFile(s);
          return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
        }
        const r = await fetch(isUrl ? s : s);
        if (!r.ok) throw new Error('fetch ' + s + ' -> ' + r.status);
        return r.arrayBuffer();
      } catch (e) {
        if (isNode) {
          const fs = await __vitePreload(() => import('./__vite-browser-external-DGN5jhtd.js'),true              ?[]:void 0);
          const buf = await fs.readFile(s);
          return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
        }
        throw e;
      }
    }
    if (isNode) {
      const fs = await __vitePreload(() => import('./__vite-browser-external-DGN5jhtd.js'),true              ?[]:void 0);
      const buf = await fs.readFile(s);
      return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
    }
    const r = await fetch(s);
    if (!r.ok) throw new Error('fetch ' + s + ' -> ' + r.status);
    return r.arrayBuffer();
  }
  throw new TypeError('load(): unsupported source');
}

class VeilText {
  constructor(instance) {
    this._exp = instance.exports;
    this._mem = instance.exports.memory;
    this._enc = new TextEncoder();
    this._dec = new TextDecoder('utf-8', { fatal: false });
    const abi = this._exp.veiltext_wasm_abi_version();
    if (abi < 2 || abi > 3) throw new Error(`VeilText wasm ABI v${abi} not supported`);
    this.abiVersion = abi;
  }

  seedFromHost(bytes = 64) {
    if (typeof this._exp.veiltext_seed_random !== 'function') return;
    const buf = new Uint8Array(bytes);
    if (globalThis.crypto && crypto.getRandomValues) crypto.getRandomValues(buf);
    else for (let i = 0; i < buf.length; i++) buf[i] = (Math.random() * 256) | 0;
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

  listAlgorithms() { return Object.keys(ALGOS); }

  encode(algo, input, opts = {}) { return this._call(algo, 0, input, 'encode', opts.key); }
  decode(algo, input, opts = {}) { return this._call(algo, 1, input, 'decode', opts.key); }
  hash(algo, input) { return this._call(algo, 0, input, 'hash'); }
  decodeBytes(algo, input, opts = {}) { return this._callBytes(algo, 1, input, 'decode', opts.key); }

  smartDecode(input, opts = {}) {
    const key = opts.key || '';
    const maxDepth = opts.maxDepth == null ? 8 : opts.maxDepth;
    const written = this._writeInput(input);
    const keyBuf = key ? this._writeInput(key) : { ptr: 0, len: 0 };
    let plaintext = '';
    let meta = { description: '', attempts: 0, still_encoded: false, steps: [] };
    try {
      if (typeof this._exp.veiltext_smart_decode !== 'function') throw new Error('smart_decode needs ABI v3+');
      const ok = this._exp.veiltext_smart_decode(written.ptr, written.len, keyBuf.ptr, keyBuf.len, maxDepth);
      if (ok !== 1) throw new VeilTextError(this._exp.veiltext_last_error(), 'smart_decode');
      const outPtr = this._exp.veiltext_result_ptr();
      const outLen = this._exp.veiltext_result_len();
      plaintext = (!outLen || !outPtr) ? '' : this._dec.decode(new Uint8Array(this._mem.buffer, outPtr, outLen));
      if (typeof this._exp.veiltext_meta_ptr === 'function') {
        const mPtr = this._exp.veiltext_meta_ptr();
        const mLen = this._exp.veiltext_meta_len();
        if (mPtr && mLen) {
          const raw = this._dec.decode(new Uint8Array(this._mem.buffer, mPtr, mLen));
          try { meta = JSON.parse(raw); } catch (e) { meta.description = raw; }
        }
      }
    } finally {
      this._exp.veiltext_clear_result();
      if (written.len > 0) this._exp.veiltext_free(written.ptr, written.len);
      if (keyBuf.len > 0) this._exp.veiltext_free(keyBuf.ptr, keyBuf.len);
    }
    return Object.assign({ plaintext: plaintext }, meta);
  }

  pipeline(steps, input, direction) {
    direction = direction || 'encode';
    // Intermediate as bytes so pure XOR / reverse do not corrupt via UTF-8.
    let cur = typeof input === 'string' ? this._enc.encode(input)
      : input instanceof Uint8Array ? input : new Uint8Array(input || []);
    // Match native executeReversePipeline: decrypt applies steps last→first.
    const list = direction === 'decode' ? steps.slice().reverse() : steps;
    for (const step of list) {
      const name = typeof step === 'string' ? step : step.type;
      const key = typeof step === 'object' ? step.key : undefined;
      cur = direction === 'encode'
        ? this._callBytes(name, 0, cur, 'encode', key)
        : this._callBytes(name, 1, cur, 'decode', key);
    }
    return this._dec.decode(cur);
  }

  _resolveAlgo(algo, op) {
    if (typeof algo === 'number') return algo;
    const meta = ALGOS[algo];
    if (!meta) throw new TypeError("unknown algorithm '" + algo + "'");
    if (op === 'hash' && meta.kind !== 'hash') throw new TypeError("'" + algo + "' is not a hash");
    return meta.id;
  }

  _writeInput(input) {
    const bytes = typeof input === 'string' ? this._enc.encode(input)
      : input instanceof Uint8Array ? input : new Uint8Array(input || []);
    if (!bytes.length) return { ptr: 0, len: 0 };
    const ptr = this._exp.veiltext_alloc(bytes.length);
    if (!ptr) throw new VeilTextError(5, 'alloc failed');
    new Uint8Array(this._mem.buffer, ptr, bytes.length).set(bytes);
    return { ptr: ptr, len: bytes.length };
  }

  _call(algo, mode, input, op, key) {
    return this._dec.decode(this._callBytes(algo, mode, input, op, key));
  }

  _callBytes(algoName, mode, input, op, key) {
    op = op || 'transform';
    const algoId = this._resolveAlgo(algoName, op);
    const written = this._writeInput(input);
    const keyBuf = !key ? { ptr: 0, len: 0 } : this._writeInput(key);
    let outCopy;
    try {
      if (keyBuf.len > 0) this.seedFromHost(32);
      const ok = typeof this._exp.veiltext_transform_keyed === 'function'
        ? this._exp.veiltext_transform_keyed(algoId, mode, written.ptr, written.len, keyBuf.ptr, keyBuf.len)
        : this._exp.veiltext_transform(algoId, mode, written.ptr, written.len);
      if (ok !== 1) throw new VeilTextError(this._exp.veiltext_last_error(), op + ' ' + algoName);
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
}

const ALGO_GROUPS = [
  { id:'base', label:'Base', items:['base64','base64url','base32','base16','base58','base85','base45','base62'] },
  { id:'crypto', label:'Crypto', items:['aes_256_gcm','aes_128_gcm','chacha20_poly1305','xchacha20_poly1305','xsalsa20_poly1305','aes_256_cbc','sm4_cbc','zuc'] },
  { id:'hash', label:'Hash', items:['sha1','sha256','sha384','sha512','sha3_256','sha3_512','blake2b_256','blake3','sm3','md5'] },
  { id:'text', label:'Text / Emoji', items:['rot13','rot47','rot5','url_encode','xor','reverse','emoji_text','ecoji','quoted_printable','uuencode','zlib_base64','morse','atbash','bacon','vigenere','keyboard_shift','rail_fence','zero_width'] },
  { id:'js', label:'JS / BF', items:['js_hex_escape','js_unicode_escape','js_binary_string','js_jjencode','js_aaencode','js_jsfuck','js_eval_wrap','js_constructor_wrap','js_base36_tostring','bf_text','bf_emoji'] },
];
function needsKey(algo){
  const k=String(algo||'');
  return k.includes('aes')||k.includes('chacha')||k.includes('xsalsa')||k.includes('sm4')||k==='zuc'||k==='sm2'||k==='xor'||k==='vigenere'||k==='rail_fence';
}

const { div, button, textarea, select, option, input, span, label, h2, p, kbd } = van.tags;
const THEMES = ["auto", "light-jade", "dark-ocean", "sakura", "midnight", "amber"];

const DEFAULT_SHORTCUTS = {
  encrypt: "Alt+Shift+E",
  decrypt: "Alt+Shift+D",
  float: "Alt+Shift+F",
};

function platformDefault() {
  const isMac = typeof navigator !== "undefined" && /Mac|iPhone|iPad/.test(navigator.platform || "");
  return {
    encrypt: isMac ? "⌥⇧E" : "Alt+Shift+E",
    decrypt: isMac ? "⌥⇧D" : "Alt+Shift+D",
    float: isMac ? "⌥⇧F" : "Alt+Shift+F",
  };
}

function normalizeCommandShortcut(shortcut) {
  if (!shortcut) return "";
  return String(shortcut)
    .replace(/Command/gi, "⌘")
    .replace(/Ctrl/gi, "Ctrl")
    .replace(/Shift/gi, "Shift")
    .replace(/\+/g, "+");
}

async function createApp(root, opts = {}) {
  const mode = opts.mode || "web";
  const isExt = mode === "popup" || mode === "float";
  const wasmUrl = opts.wasmUrl || new URL("/assets/veiltext-core-CS69Boqh.wasm", import.meta.url).href;
  const vt = await load(wasmUrl);

  const page = van.state("encrypt");
  const theme = van.state(
    (typeof localStorage !== "undefined" && localStorage.getItem("vt-theme")) || "auto",
  );
  const algo = van.state("base64");
  const key = van.state("");
  const inputText = van.state("");
  const outputText = van.state("");
  const pipeline = van.state([]);
  const smartInfo = van.state("");
  const toast = van.state(null);
  const busy = van.state(false);
  const copied = van.state("");
  const shortcuts = van.state({ ...platformDefault(), ...(opts.shortcuts || {}) });

  // WebExtensions API (Chrome `chrome` or Firefox `browser`)
  const extApi =
    typeof globalThis.browser !== "undefined"
      ? globalThis.browser
      : typeof globalThis.chrome !== "undefined"
        ? globalThis.chrome
        : null;
  const isFirefoxUa =
    typeof navigator !== "undefined" && /firefox/i.test(navigator.userAgent || "");

  // Persist last algorithm / key preference for content-script quick encrypt.
  const persistPrefs = async () => {
    try {
      if (extApi?.storage?.local) {
        await extApi.storage.local.set({
          vt_pref_algo: algo.val,
          vt_pref_key: key.val,
          vt_pref_pipeline: pipeline.val,
        });
      } else if (typeof localStorage !== "undefined") {
        localStorage.setItem("vt-pref-algo", algo.val);
        localStorage.setItem("vt-pref-key", key.val);
      }
    } catch {
      /* ignore */
    }
  };

  const loadPrefs = async () => {
    try {
      if (extApi?.storage?.local) {
        const data = await extApi.storage.local.get([
          "vt_pref_algo",
          "vt_pref_key",
          "vt_pref_pipeline",
        ]);
        if (data.vt_pref_algo) algo.val = data.vt_pref_algo;
        if (typeof data.vt_pref_key === "string") key.val = data.vt_pref_key;
        if (Array.isArray(data.vt_pref_pipeline)) pipeline.val = data.vt_pref_pipeline;
      } else if (typeof localStorage !== "undefined") {
        const a = localStorage.getItem("vt-pref-algo");
        const k = localStorage.getItem("vt-pref-key");
        if (a) algo.val = a;
        if (k != null) key.val = k;
      }
    } catch {
      /* ignore */
    }
  };

  // Resolve real browser command bindings when available.
  if (extApi?.commands?.getAll) {
    try {
      const cmds = await extApi.commands.getAll();
      const map = { ...shortcuts.val };
      for (const c of cmds || []) {
        const sc = normalizeCommandShortcut(c.shortcut);
        if (!sc) continue;
        if (c.name === "encrypt-selection") map.encrypt = sc;
        if (c.name === "decrypt-selection") map.decrypt = sc;
        if (c.name === "toggle-float") map.float = sc;
      }
      shortcuts.val = map;
    } catch {
      /* keep defaults */
    }
  }

  await loadPrefs();

  const applyTheme = (t) => {
    if (!t || t === "auto") document.documentElement.removeAttribute("data-theme");
    else document.documentElement.setAttribute("data-theme", t);
    try {
      localStorage.setItem("vt-theme", t || "auto");
    } catch {
      /* ignore */
    }
  };
  applyTheme(theme.val);

  const showToast = (msg, kind = "ok") => {
    toast.val = { msg, kind };
    setTimeout(() => {
      if (toast.val && toast.val.msg === msg) toast.val = null;
    }, 2200);
  };

  const addStep = () => {
    pipeline.val = [...pipeline.val, algo.val];
    persistPrefs();
  };
  const removeStep = (i) => {
    const next = pipeline.val.slice();
    next.splice(i, 1);
    pipeline.val = next;
    persistPrefs();
  };
  const clearPipeline = () => {
    pipeline.val = [];
    persistPrefs();
  };
  const currentSteps = () => {
    const steps = pipeline.val.length ? pipeline.val : [algo.val];
    return steps.map((type) => (needsKey(type) ? { type, key: key.val } : { type }));
  };

  const runEncode = async () => {
    if (!inputText.val) return showToast("请输入文本", "error");
    const steps = currentSteps();
    if (steps.some((s) => needsKey(s.type) && !key.val)) return showToast("该算法需要密钥", "error");
    busy.val = true;
    try {
      const out = vt.pipeline(steps, inputText.val, "encode");
      if (out == null || out === "") {
        outputText.val = "";
        return showToast("加密结果为空", "error");
      }
      outputText.val = out;
      smartInfo.val = "加密: " + steps.map((s) => s.type).join(" → ");
      await persistPrefs();
      showToast("加密完成");
    } catch (e) {
      outputText.val = "";
      smartInfo.val = "错误: " + String(e.message || e);
      showToast(String(e.message || e), "error");
    } finally {
      busy.val = false;
    }
  };

  const runDecode = async () => {
    if (!inputText.val) return showToast("请输入密文", "error");
    const steps = currentSteps();
    if (steps.some((s) => needsKey(s.type) && !key.val)) return showToast("该算法需要密钥", "error");
    busy.val = true;
    try {
      // Native /api/decrypt reverses pipeline order (last step first).
      const out = vt.pipeline(steps, inputText.val, "decode");
      if (out == null || out === "") {
        outputText.val = "";
        smartInfo.val = "解密结果为空 · 检查算法/管线顺序/密钥是否与加密一致";
        return showToast("解密结果为空（算法或密钥可能不对）", "error");
      }
      outputText.val = out;
      smartInfo.val = "解密: undo " + steps.map((s) => s.type).reverse().join(" → ");
      showToast("解密完成");
    } catch (e) {
      outputText.val = "";
      smartInfo.val = "解密失败: " + String(e.message || e) + " · 请确认管线顺序与加密时相同（系统会自动反向）";
      showToast(String(e.message || e), "error");
    } finally {
      busy.val = false;
    }
  };

  const runSmart = async () => {
    if (!inputText.val) return showToast("请输入密文", "error");
    busy.val = true;
    try {
      const r = vt.smartDecode(inputText.val, { key: key.val, maxDepth: 8 });
      const out = r.plaintext == null ? "" : r.plaintext;
      outputText.val = out;
      const steps = Array.isArray(r.steps) ? r.steps.join(" → ") : "";
      smartInfo.val =
        `${r.description || "AI decode"}` +
        (steps ? ` · ${steps}` : "") +
        ` · attempts=${r.attempts || 0}` +
        (r.still_encoded ? " · still encoded" : "");
      if (!out && r.still_encoded) {
        showToast("未能解密（可能需要密钥或指定管线）", "error");
      } else if (out === inputText.val && (!r.steps || !r.steps.length)) {
        showToast("未识别到编码层 · 可手动选算法解密或填写密钥后再试", "error");
      } else {
        showToast(r.still_encoded ? "部分解码" : "智能解密完成", r.still_encoded ? "error" : "ok");
      }
    } catch (e) {
      outputText.val = "";
      smartInfo.val = "AI 解密失败: " + String(e.message || e);
      showToast(String(e.message || e), "error");
    } finally {
      busy.val = false;
    }
  };

  const markCopied = (which, okMsg) => {
    copied.val = which;
    showToast(okMsg);
    setTimeout(() => {
      if (copied.val === which) copied.val = "";
    }, 1600);
  };

  const copyOut = async () => {
    if (!outputText.val) return showToast("没有可复制的结果", "error");
    try {
      await navigator.clipboard.writeText(outputText.val || "");
      markCopied("out", "已复制结果");
    } catch {
      showToast("复制失败", "error");
    }
  };

  const copyIn = async () => {
    if (!inputText.val) return showToast("输入为空", "error");
    try {
      await navigator.clipboard.writeText(inputText.val || "");
      markCopied("in", "已复制输入");
    } catch {
      showToast("复制失败", "error");
    }
  };

  const pasteIn = async () => {
    try {
      const text = await navigator.clipboard.readText();
      if (!text) return showToast("剪贴板为空", "error");
      inputText.val = text;
      markCopied("paste", "已粘贴");
    } catch {
      showToast("无法读取剪贴板（需权限）", "error");
    }
  };

  const readClipboardSmart = async () => {
    try {
      const text = await navigator.clipboard.readText();
      if (!text) return showToast("剪贴板为空", "error");
      inputText.val = text;
      page.val = "encrypt";
      await runSmart();
    } catch {
      showToast("无法读取剪贴板（需权限）", "error");
    }
  };

  const swapIO = () => {
    const a = inputText.val;
    inputText.val = outputText.val || "";
    outputText.val = a || "";
    showToast("已交换输入/输出");
  };

  const useOutAsIn = () => {
    if (!outputText.val) return showToast("结果为空", "error");
    inputText.val = outputText.val;
    showToast("结果已填入输入");
  };

  const clearAll = () => {
    inputText.val = "";
    outputText.val = "";
    smartInfo.val = "";
    showToast("已清空");
  };

  const openShortcutsPage = async () => {
    try {
      if (extApi?.tabs?.create) {
        // Firefox manages shortcuts under about:addons (gear → Manage Extension Shortcuts)
        const url = isFirefoxUa ? "about:addons" : "chrome://extensions/shortcuts";
        await extApi.tabs.create({ url });
        if (isFirefoxUa) {
          showToast("在附加组件页：齿轮 → 管理扩展快捷键");
        }
      } else {
        showToast(
          isFirefoxUa
            ? "请打开 about:addons → 管理扩展快捷键"
            : "请在 chrome://extensions/shortcuts 修改快捷键",
          "error",
        );
      }
    } catch {
      showToast(
        isFirefoxUa
          ? "请打开 about:addons → 管理扩展快捷键"
          : "请打开 chrome://extensions/shortcuts",
        "error",
      );
    }
  };

  root.__vt = {
    runEncode,
    runDecode,
    runSmart,
    readClipboard: readClipboardSmart,
    pasteIn,
    copyOut,
    swapIO,
    clearAll,
    setInput: (t) => {
      inputText.val = t || "";
    },
    setKey: (k) => {
      key.val = k || "";
    },
    setAlgo: (a) => {
      if (a) algo.val = a;
    },
    getOutput: () => outputText.val,
    getInput: () => inputText.val,
    vt,
  };

  const navBtn = (id, labelText, icon) =>
    button(
      {
        class: () => "vt-nav" + (page.val === id ? " active" : ""),
        onclick: () => (page.val = id),
        title: labelText,
      },
      icon,
      labelText,
    );

  const algoSelect = () =>
    select(
      {
        class: "vt-select",
        value: () => algo.val,
        onchange: (e) => {
          algo.val = e.target.value;
          persistPrefs();
        },
      },
      ALGO_GROUPS.flatMap((g) =>
        g.items.map((name) => option({ value: name }, `${g.label}: ${name}`)),
      ),
    );

  // VanJS: never return a bare Element[] from a binding — it stringifies to
  // "[object HTMLSpanElement],...". Always wrap chips in a container node.
  const pipelineView = () =>
    div(
      { class: "vt-pipeline-bar" },
      () => {
        if (!pipeline.val.length) {
          return span({ class: "vt-pipeline-empty" }, "管线：当前算法");
        }
        return div(
          { class: "vt-chips" },
          ...pipeline.val.flatMap((s, i) => {
            const chip = span(
              { class: "vt-chip" },
              String(s),
              button({ type: "button", onclick: () => removeStep(i), title: "移除步骤" }, "×"),
            );
            if (i === pipeline.val.length - 1) return [chip];
            return [chip, span({ class: "vt-pipeline-arrow" }, "→")];
          }),
        );
      },
      () =>
        pipeline.val.length
          ? button(
              { class: "vt-icon-btn", type: "button", onclick: clearPipeline, title: "清空管线" },
              "清空",
            )
          : span(),
    );

  // Compact footer only — keeps primary I/O uncluttered
  const shortcutFooter = () =>
    div(
      { class: "vt-shortcuts vt-shortcuts-footer" },
      div(
        { class: "vt-shortcuts-footer-row" },
        span({ class: "vt-muted" }, "快捷键"),
        kbd(() => shortcuts.val.encrypt || DEFAULT_SHORTCUTS.encrypt),
        span({ class: "vt-muted" }, "加密"),
        kbd(() => shortcuts.val.decrypt || DEFAULT_SHORTCUTS.decrypt),
        span({ class: "vt-muted" }, "AI解密"),
        kbd(() => shortcuts.val.float || DEFAULT_SHORTCUTS.float),
        span({ class: "vt-muted" }, "浮窗"),
        button(
          {
            class: "vt-btn vt-btn-ghost vt-btn-sm",
            type: "button",
            title: "在浏览器中自定义快捷键",
            onclick: openShortcutsPage,
          },
          "自定义",
        ),
      ),
    );

  const actionBar = () =>
    div(
      { class: "vt-actions" },
      button(
        {
          class: "vt-btn vt-btn-primary",
          type: "button",
          disabled: () => busy.val,
          title: () => (isExt ? `加密 · ${shortcuts.val.encrypt}` : "加密"),
          onclick: runEncode,
        },
        "加密",
      ),
      button(
        {
          class: "vt-btn vt-btn-secondary",
          type: "button",
          disabled: () => busy.val,
          title: "按当前算法/管线逆向解密",
          onclick: runDecode,
        },
        "解密",
      ),
      button(
        {
          class: "vt-btn vt-btn-secondary",
          type: "button",
          disabled: () => busy.val,
          title: () => (isExt ? `AI 智能解密 · ${shortcuts.val.decrypt}` : "AI 智能解密"),
          onclick: runSmart,
        },
        "AI 解密",
      ),
      button(
        {
          class: "vt-icon-btn",
          type: "button",
          title: "粘贴剪贴板并智能解密",
          onclick: readClipboardSmart,
        },
        "剪贴板解密",
      ),
    );

  const encryptPage = () =>
    div(
      { class: "vt-card vt-work" },
      div(
        { class: "vt-toolbar" },
        div({ class: "vt-toolbar-algo" }, algoSelect()),
        button({ class: "vt-icon-btn", type: "button", onclick: addStep, title: "把当前算法加入管线" }, "加入管线"),
        input({
          class: "vt-input vt-key",
          value: () => key.val,
          oninput: (e) => {
            key.val = e.target.value;
            persistPrefs();
          },
          placeholder: "密钥（可选）",
          title: "AES/SM4/ZUC/XOR/Vigenère；Rail 填轨数如 3",
        }),
      ),
      pipelineView,
      div(
        { class: "vt-io" },
        div(
          { class: "vt-io-hd" },
          span({ class: "vt-label" }, "输入"),
          div(
            { class: "vt-io-actions" },
            button(
              { class: "vt-icon-btn", type: "button", onclick: pasteIn, title: "从剪贴板粘贴" },
              () => (copied.val === "paste" ? "已粘贴" : "粘贴"),
            ),
            button(
              { class: "vt-icon-btn", type: "button", onclick: copyIn, title: "复制输入" },
              () => (copied.val === "in" ? "已复制" : "复制"),
            ),
          ),
        ),
        textarea({
          class: "vt-area",
          value: () => inputText.val,
          oninput: (e) => (inputText.val = e.target.value),
          placeholder: "明文或密文",
        }),
      ),
      actionBar(),
      div(
        { class: "vt-io" },
        div(
          { class: "vt-io-hd" },
          span({ class: "vt-label" }, "输出"),
          div(
            { class: "vt-io-actions" },
            button(
              { class: "vt-icon-btn", type: "button", onclick: copyOut, title: "复制结果" },
              () => (copied.val === "out" ? "已复制" : "复制"),
            ),
            button(
              { class: "vt-icon-btn", type: "button", onclick: useOutAsIn, title: "结果填入输入" },
              "填入输入",
            ),
          ),
        ),
        textarea({
          class: "vt-area vt-area-out",
          readOnly: true,
          value: () => outputText.val,
          placeholder: "结果",
        }),
      ),
      p({ class: "vt-muted vt-info" }, () => smartInfo.val || ""),
      div(
        { class: "vt-extra-actions" },
        button({ class: "vt-icon-btn", type: "button", title: "交换输入输出", onclick: swapIO }, "交换"),
        button({ class: "vt-icon-btn", type: "button", title: "清空输入输出", onclick: clearAll }, "清空"),
      ),
      p(
        { class: "vt-muted vt-hint" },
        () =>
          pipeline.val.length
            ? `管线 ${pipeline.val.length} 步 · 解密时自动反向`
            : "未添加管线时使用当前算法；解密自动反向",
      ),
      isExt ? shortcutFooter() : null,
    );

  const toolsPage = () =>
    div(
      { class: "vt-card" },
      h2({ class: "vt-title" }, "Settings / Help"),
      p(
        { class: "vt-muted" },
        `WASM ABI ${vt.abiVersion} · algorithms: ${vt.listAlgorithms().length}`,
      ),
      div(
        { class: "vt-row" },
        label({ class: "vt-label" }, "主题"),
        select(
          {
            class: "vt-select",
            style: "max-width:220px",
            value: () => theme.val,
            onchange: (e) => {
              theme.val = e.target.value;
              applyTheme(theme.val);
            },
          },
          THEMES.map((t) => option({ value: t }, t)),
        ),
      ),
      isExt
        ? div(
            { class: "vt-help" },
            h2({ class: "vt-subtitle" }, "扩展能力"),
            p("• 工具栏弹窗：完整加解密 / 管线 / AI 解密"),
            p("• 浮窗：页面内独立面板（不离开当前页）"),
            p("• 右键选中文本：加密 / AI 解密 / 打开浮窗"),
            p("• 快捷键作用于「当前标签页选中文本」，无选中则用剪贴板"),
            p("• 快速加密使用弹窗里保存的算法 / 密钥 / 管线偏好"),
            p("• 支持 Chrome / Edge / Firefox（同一套 extension/dist）"),
            isExt ? shortcutFooter() : null,
            button(
              { class: "vt-btn vt-btn-secondary", type: "button", onclick: openShortcutsPage },
              "打开浏览器快捷键设置",
            ),
          )
        : null,
      div(
        {
          class: "vt-result",
          // Nested scroll only on full web app; extension uses the single .vt-ext-body scroller
          style: isExt ? "" : "max-height:240px;overflow:auto",
        },
        () => vt.supportedAlgorithms(),
      ),
    );

  const toastView = () => () =>
    toast.val
      ? div(
          { class: "vt-toast " + (toast.val.kind === "error" ? "error" : "ok") },
          toast.val.msg,
        )
      : null;

  if (mode === "float" || mode === "popup") {
    // Mark document so CSS can lock page scroll (prevents double scrollbars).
    try {
      document.documentElement.classList.add("vt-ext-shell");
      document.documentElement.dataset.vtMode = mode;
      document.body?.classList?.add("vt-ext-shell");
    } catch {
      /* ignore */
    }

    root.replaceChildren();
    van.add(
      root,
      div(
        {
          class: mode === "float" ? "vt-float" : "vt-popup",
        },
        mode === "float"
          ? div(
              { class: "vt-float-hd" },
              span("VeilText"),
              div(
                { class: "vt-float-hd-actions" },
                button(
                  {
                    type: "button",
                    class: "vt-btn vt-btn-ghost vt-btn-sm",
                    title: "帮助 / 设置",
                    onclick: () => (page.val = page.val === "tools" ? "encrypt" : "tools"),
                  },
                  "?",
                ),
                button(
                  {
                    type: "button",
                    title: "关闭浮窗",
                    onclick: () => opts.onClose && opts.onClose(),
                  },
                  "×",
                ),
              ),
            )
          : div(
              { class: "vt-popup-hd" },
              span({ class: "vt-popup-brand" }, "VeilText"),
              div(
                { class: "vt-popup-tabs" },
                button(
                  {
                    type: "button",
                    class: () => "vt-tab" + (page.val === "encrypt" ? " active" : ""),
                    onclick: () => (page.val = "encrypt"),
                  },
                  "加解密",
                ),
                button(
                  {
                    type: "button",
                    class: () => "vt-tab" + (page.val === "tools" ? " active" : ""),
                    onclick: () => (page.val = "tools"),
                  },
                  "帮助",
                ),
              ),
            ),
        // Single scroll container — header stays pinned
        div(
          { class: "vt-ext-body" },
          () => (page.val === "tools" ? toolsPage() : encryptPage()),
        ),
        toastView(),
      ),
    );
  } else {
    van.add(
      root,
      div(
        { class: "vt-app" },
        div(
          { class: "vt-sidebar" },
          div({ class: "vt-logo" }, "VT"),
          navBtn("encrypt", "加解密", "🔐"),
          navBtn("tools", "设置", "⚙"),
        ),
        div({ class: "vt-main" }, () => (page.val === "tools" ? toolsPage() : encryptPage())),
        toastView(),
      ),
    );
  }

  return root.__vt;
}

export { createApp as c };
