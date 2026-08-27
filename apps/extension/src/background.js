import browser from "./browser-api.js";

const MENU = {
  encrypt: "vt-encrypt",
  decrypt: "vt-decrypt",
  decode: "vt-decode",
  float: "vt-float",
  encryptClip: "vt-encrypt-clip",
  decryptClip: "vt-decrypt-clip",
};

function createMenus() {
  // Chrome may invoke both callback and returned Promise — guard once.
  let built = false;
  const build = () => {
    if (built) return;
    built = true;
    const items = [
      {
        id: "vt-root",
        title: "VeilText",
        contexts: ["selection", "page", "editable"],
      },
      {
        id: MENU.encrypt,
        parentId: "vt-root",
        title: "加密选中文本  (Alt+Shift+E)",
        contexts: ["selection"],
      },
      {
        id: MENU.decrypt,
        parentId: "vt-root",
        title: "AI 智能解密选中  (Alt+Shift+D)",
        contexts: ["selection"],
      },
      {
        id: MENU.decode,
        parentId: "vt-root",
        title: "按弹窗管线解密选中",
        contexts: ["selection"],
      },
      {
        id: MENU.float,
        parentId: "vt-root",
        title: "打开/关闭浮窗  (Alt+Shift+F)",
        contexts: ["page", "selection", "editable"],
      },
      {
        id: MENU.encryptClip,
        parentId: "vt-root",
        title: "加密剪贴板",
        contexts: ["page", "editable"],
      },
      {
        id: MENU.decryptClip,
        parentId: "vt-root",
        title: "AI 解密剪贴板",
        contexts: ["page", "editable"],
      },
    ];
    for (const item of items) {
      try {
        browser.contextMenus.create(item);
      } catch {
        /* ignore duplicate id races */
      }
    }
  };

  try {
    const p = browser.contextMenus.removeAll(() => build());
    if (p && typeof p.then === "function") {
      // Prefer Promise path; ignore second callback via `built` flag.
      p.then(build).catch(build);
    }
  } catch {
    build();
  }
}

browser.runtime.onInstalled.addListener(createMenus);
browser.runtime.onStartup?.addListener?.(createMenus);

async function sendToActiveTab(message) {
  const tabs = await browser.tabs.query({ active: true, currentWindow: true });
  const tab = tabs?.[0];
  if (!tab?.id) return { ok: false, error: "no-tab" };
  // Restricted pages cannot host content scripts (Chrome/Firefox)
  if (
    tab.url &&
    /^(chrome|edge|about|devtools|chrome-extension|moz-extension|resource):/i.test(tab.url)
  ) {
    return { ok: false, error: "restricted-page" };
  }
  try {
    return await browser.tabs.sendMessage(tab.id, message);
  } catch {
    try {
      // Firefox MV3 / Chrome scripting API
      if (browser.scripting?.executeScript) {
        await browser.scripting.executeScript({
          target: { tabId: tab.id },
          files: ["content.js"],
        });
      } else if (browser.tabs?.executeScript) {
        // Older Firefox fallback
        await browser.tabs.executeScript(tab.id, { file: "content.js" });
      }
      return await browser.tabs.sendMessage(tab.id, message);
    } catch (e) {
      return { ok: false, error: String(e?.message || e) };
    }
  }
}

browser.contextMenus.onClicked.addListener(async (info) => {
  const text = info.selectionText || "";
  if (info.menuItemId === MENU.encrypt) {
    await sendToActiveTab({ type: "vt-action", action: "encrypt", text });
  } else if (info.menuItemId === MENU.decrypt) {
    await sendToActiveTab({ type: "vt-action", action: "smart", text });
  } else if (info.menuItemId === MENU.decode) {
    await sendToActiveTab({ type: "vt-action", action: "decode", text });
  } else if (info.menuItemId === MENU.float) {
    await sendToActiveTab({ type: "vt-action", action: "float", text });
  } else if (info.menuItemId === MENU.encryptClip) {
    await sendToActiveTab({ type: "vt-action", action: "encrypt", text: "" });
  } else if (info.menuItemId === MENU.decryptClip) {
    await sendToActiveTab({ type: "vt-action", action: "smart", text: "" });
  }
});

browser.commands.onCommand.addListener(async (command) => {
  if (command === "encrypt-selection") {
    await sendToActiveTab({ type: "vt-action", action: "encrypt", text: "" });
  } else if (command === "decrypt-selection") {
    await sendToActiveTab({ type: "vt-action", action: "smart", text: "" });
  } else if (command === "toggle-float") {
    await sendToActiveTab({ type: "vt-action", action: "float", text: "" });
  }
});

// Let popup query current command bindings (optional helper).
browser.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
  if (msg?.type === "vt-get-commands") {
    const p = browser.commands.getAll();
    if (p && typeof p.then === "function") {
      p.then((cmds) => sendResponse({ ok: true, commands: cmds || [] }));
      return true;
    }
    browser.commands.getAll((cmds) =>
      sendResponse({ ok: true, commands: cmds || [] }),
    );
    return true;
  }
});
