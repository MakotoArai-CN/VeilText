/**
 * Cross-browser WebExtensions API (Chrome + Firefox).
 * Prefer `browser` (Promise-based); fall back to `chrome`.
 */
const api =
  typeof globalThis.browser !== "undefined"
    ? globalThis.browser
    : typeof globalThis.chrome !== "undefined"
      ? globalThis.chrome
      : null;

if (!api) {
  console.warn("[VeilText] No WebExtensions API (browser/chrome) found");
}

export { api as a };
