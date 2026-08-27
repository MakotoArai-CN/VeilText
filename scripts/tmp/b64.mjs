import { load } from "../../packages/core/veiltext.js";
import path from "node:path"; import { fileURLToPath } from "node:url";
const __d = path.dirname(fileURLToPath(import.meta.url));
const vt = await load(path.resolve(__d, "../../packages/core/wasm/veiltext-core.wasm"));
const CASES = [
  "Hello, world!", "hello", "hi", "test", "abc", "A", "AB", "ABC",
  "The quick brown fox jumps over the lazy dog.",
  "user@example.com", "flag{test_flag_here}",
  '{"user":"alice","role":"admin"}',
  "https://example.com/api?x=1", "Password: hunter2",
  "1234567890", "SELECT * FROM users;",
  "你好世界", "こんにちは", "Hello 世界 123",
  "veiltext", "secret message", "This is a test.",
  "a", "ab", "abcd", "abcde", "abcdef",
  "Order #12345 shipped.", "console.log('x')",
  "The rain in Spain.", "Meeting at 3pm today",
];
let fail = 0;
for (const p of CASES) {
  const ct = vt.pipeline([{type:"base64"}], p, "encode");
  let r;
  try { r = vt.smartDecode(ct, { key:"", maxDepth: 8 }); } catch(e){ console.log(`THROW  ${JSON.stringify(p)} -> ${ct}: ${e.message}`); fail++; continue; }
  if (r.plaintext !== p) { fail++; console.log(`FAIL   ${JSON.stringify(p)}\n  ct=${ct}\n  got=${JSON.stringify(r.plaintext)}\n  steps=${JSON.stringify(r.steps)} still=${r.still_encoded}`); }
}
console.log(`\nbase64 single-layer: ${CASES.length - fail}/${CASES.length} pass`);
