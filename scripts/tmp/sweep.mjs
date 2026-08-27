import { load } from "../../packages/core/veiltext.js";
import path from "node:path"; import { fileURLToPath } from "node:url";
const __d = path.dirname(fileURLToPath(import.meta.url));
const vt = await load(path.resolve(__d, "../../packages/core/wasm/veiltext-core.wasm"));

const CORPUS = [
  "Hello, world!", "hello", "hi", "test", "abc", "A", "AB", "ABC", "abcd",
  "The quick brown fox jumps over the lazy dog.",
  "user@example.com", "flag{test_flag_here}", '{"user":"alice","role":"admin"}',
  "https://example.com/api?x=1", "Password: hunter2", "1234567890",
  "SELECT * FROM users;", "你好世界", "こんにちは", "Hello 世界 123",
  "veiltext", "secret message", "This is a test.",
  "Order #12345 shipped.", "console.log('x')", "The rain in Spain.",
  "Meeting at 3pm today", "a b c d e f", "12345", "!@#$%^&*()",
  "The temperature outside reads twenty-two degrees celsius.",
  "Deployment finished successfully at 09:15 UTC.",
];
const ALGOS = ["base64","base64url","base32","base58","base16","base85","base45","base62",
  "rot13","atbash","url_encode","quoted_printable","zlib_base64","morse","reverse","rot5","binary","decimal","octal"];

const results = {};
for (const algo of ALGOS) {
  let pass=0, tot=0, samples=[];
  for (const p of CORPUS) {
    let ct;
    try { ct = vt.pipeline([{type:algo}], p, "encode"); } catch { continue; }
    tot++;
    let r;
    try { r = vt.smartDecode(ct, { key:"", maxDepth: 8 }); }
    catch(e){ samples.push({p, ct, err:e.message}); continue; }
    const got = String(r.plaintext ?? "");
    const ok = (algo==="morse") ? got.toLowerCase()===p.toLowerCase() : got===p;
    if (ok) pass++; else if (samples.length<3) samples.push({p, ct, got, steps:r.steps});
  }
  results[algo] = {pass, tot, samples};
}
for (const [a,{pass,tot,samples}] of Object.entries(results)) {
  const mark = pass===tot ? "OK  " : "FAIL";
  console.log(`${mark} ${a.padEnd(18)} ${pass}/${tot}`);
  if (pass!==tot) for (const s of samples) console.log(`       in=${JSON.stringify(s.p)} ct=${JSON.stringify(String(s.ct).slice(0,60))}\n         got=${JSON.stringify(s.got)} err=${s.err||""} steps=${JSON.stringify(s.steps||[])}`);
}
