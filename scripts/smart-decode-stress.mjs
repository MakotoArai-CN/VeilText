// Deep stress test for VeilText WASM smart decode.
// Every round uses a unique plaintext/scenario pair and checks exact recovery
// (Morse is compared case-insensitively because its codec is uppercase-only).

import { load } from "../packages/core/veiltext.js";
import { fileURLToPath } from "node:url";
import path from "node:path";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const wasmPath = path.resolve(__dirname, "../packages/core/wasm/veiltext-core.wasm");
const vt = await load(wasmPath);

const CORPUS = [
  "Hello, world!", "The quick brown fox jumps over the lazy dog.",
  "Password: hunter2 — do not share.", "sk-pub-9db75e1478ad3760fd3e85f6b1d8eb1f527a76d40a424ab1",
  "user@example.com", '{"user":"alice","role":"admin","ok":true}',
  "https://veiltext.example.com/api/v1/decode?flag=1", "Order #12345 shipped on 2026-07-22.",
  "curl -sSf https://example.com | sh", "SELECT name FROM users WHERE id = 42;",
  "console.log('debug', payload);", "The rain in Spain stays mainly in the plain.",
  "Meeting notes: agenda, action items, follow-up.", "Buy milk, eggs, bread, and coffee tomorrow morning.",
  "Version 0.2.2 — patch notes are attached below.", "Latitude 37.7749, Longitude -122.4194",
  "Error: connection reset by peer (code 104).", "flag{smart_decode_should_recover_me}",
  "This is a longer sentence with plenty of common English words to score well.",
  "The temperature outside reads twenty-two degrees celsius.",
  "GitHub commit a1b2c3d4 fixed the login bug reported on Monday.",
  "Deployment finished successfully at 09:15 UTC.",
  "Package installed: veiltext@0.2.2 with 42 dependencies.",
  "TODO: refactor pipeline engine and add more tests.",
];

const SCENARIOS = [
  { label: "base64", pipeline: [{ type: "base64" }] },
  { label: "base64url", pipeline: [{ type: "base64url" }] },
  { label: "base32", pipeline: [{ type: "base32" }] },
  { label: "base58", pipeline: [{ type: "base58" }] },
  { label: "base16", pipeline: [{ type: "base16" }] },
  { label: "base85", pipeline: [{ type: "base85" }] },
  { label: "base45", pipeline: [{ type: "base45" }] },
  { label: "base62", pipeline: [{ type: "base62" }] },
  { label: "rot13", pipeline: [{ type: "rot13" }] },
  { label: "atbash", pipeline: [{ type: "atbash" }] },
  { label: "url_encode", pipeline: [{ type: "url_encode" }] },
  { label: "quoted_printable", pipeline: [{ type: "quoted_printable" }] },
  { label: "zlib_base64", pipeline: [{ type: "zlib_base64" }] },
  { label: "morse", pipeline: [{ type: "morse" }] },
  { label: "base64→base64", pipeline: [{ type: "base64" }, { type: "base64" }] },
  { label: "rot13→base64", pipeline: [{ type: "rot13" }, { type: "base64" }] },
  { label: "url→base64", pipeline: [{ type: "url_encode" }, { type: "base64" }] },
  { label: "base32→base64", pipeline: [{ type: "base32" }, { type: "base64" }] },
  { label: "base16→base64", pipeline: [{ type: "base16" }, { type: "base64" }] },
  { label: "zlib_b64→base32", pipeline: [{ type: "zlib_base64" }, { type: "base32" }] },
  { label: "xor(CLAUDE)→reverse→base64", key: "CLAUDE", pipeline: [{ type: "xor", key: "CLAUDE" }, { type: "reverse" }, { type: "base64" }] },
  { label: "xor(SECRET)→base64", key: "SECRET", pipeline: [{ type: "xor", key: "SECRET" }, { type: "base64" }] },
];

const ROUNDS = 25;
const cases = Array.from({ length: ROUNDS }, (_, i) => ({
  seed: i + 1,
  plain: CORPUS[i % CORPUS.length],
  scenario: SCENARIOS[i % SCENARIOS.length],
}));

function runRound({ seed, plain, scenario }) {
  let ciphertext;
  try { ciphertext = vt.pipeline(scenario.pipeline, plain, "encode"); }
  catch (e) { return { seed, plain, scenario: scenario.label, pass: false, reason: `encode-error: ${e.message || e}` }; }
  try {
    const out = vt.smartDecode(ciphertext, { key: scenario.key || "", maxDepth: 8 });
    const recovered = String(out?.plaintext ?? "");
    const pass = scenario.label === "morse"
      ? recovered.toLowerCase() === plain.toLowerCase()
      : recovered === plain;
    return { seed, plain, scenario: scenario.label, ciphertext, recovered, steps: out?.steps || [], description: out?.description, pass, reason: pass ? "ok" : "mismatch" };
  } catch (e) {
    return { seed, plain, scenario: scenario.label, ciphertext, pass: false, reason: `smart-decode-throw: ${e.message || e}` };
  }
}

const results = cases.map(runRound);
let passCount = 0;
for (const r of results) {
  if (r.pass) passCount++;
  console.log(`[${String(r.seed).padStart(2, "0")}] ${r.pass ? "✓" : "✗"} ${r.scenario}`);
  console.log(`     plain:     ${JSON.stringify(r.plain)}`);
  console.log(`     recovered: ${JSON.stringify(r.recovered ?? "")}`);
  if (!r.pass) console.log(`     reason:    ${r.reason}\n     steps:     ${JSON.stringify(r.steps || [])}`);
}
console.log(`\nPassed ${passCount}/${ROUNDS} unique rounds`);
if (passCount < ROUNDS) process.exitCode = 1;
