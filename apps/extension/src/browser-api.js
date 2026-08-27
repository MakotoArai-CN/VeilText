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

export default api;

export function isFirefox() {
  try {
    return (
      typeof navigator !== "undefined" &&
      /firefox/i.test(navigator.userAgent || "")
    );
  } catch {
    return false;
  }
}

/** Open the browser page where users can edit extension shortcuts. */
export async function openExtensionShortcutsPage() {
  if (!api?.tabs?.create) {
    throw new Error("tabs API unavailable");
  }
  // Firefox: about:addons (Manage Extension Shortcuts is under the gear menu)
  // Chrome/Edge: dedicated shortcuts page
  const url = isFirefox() ? "about:addons" : "chrome://extensions/shortcuts";
  await api.tabs.create({ url });
}
