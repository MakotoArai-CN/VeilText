// VeilText WASM JS bindings — vanilla ES module, zero dependencies.
// ABI v3: keyed transforms + smart decode + host RNG seeding.

export const ALGOS = Object.freeze({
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

const MODE_ENCODE = 0;
const MODE_DECODE = 1;
const ERROR_MESSAGES = {
  0: 'ok', 1: 'invalid input pointer', 2: 'unknown algorithm id', 3: 'invalid mode',
  4: 'transform failed (malformed input?)', 5: 'out of memory', 6: 'missing key',
};

export class VeilTextError extends Error {
  constructor(code, hint) {
    super(`VeilText[${code}]: ${ERROR_MESSAGES[code] || 'unknown'}${hint ? ' (' + hint + ')' : ''}`);
    this.name = 'VeilTextError';
    this.code = code;
  }
}

export async function load(source) {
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
          const fs = await import('node:fs/promises');
          const buf = await fs.readFile(s);
          return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
        }
        const r = await fetch(isUrl ? s : s);
        if (!r.ok) throw new Error('fetch ' + s + ' -> ' + r.status);
        return r.arrayBuffer();
      } catch (e) {
        if (isNode) {
          const fs = await import('node:fs/promises');
          const buf = await fs.readFile(s);
          return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
        }
        throw e;
      }
    }
    if (isNode) {
      const fs = await import('node:fs/promises');
      const buf = await fs.readFile(s);
      return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
    }
    const r = await fetch(s);
    if (!r.ok) throw new Error('fetch ' + s + ' -> ' + r.status);
    return r.arrayBuffer();
  }
  throw new TypeError('load(): unsupported source');
}

function looksLikeNodePath(s) {
  if (typeof s !== 'string') return false;
  const isNode = typeof process !== 'undefined' && process.versions && process.versions.node;
  return isNode && !/^[a-z][a-z0-9+.-]*:/i.test(s);
}

export class VeilText {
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

export default load;
