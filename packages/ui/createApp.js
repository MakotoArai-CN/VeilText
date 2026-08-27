import van from "vanjs-core";
import { load, ALGO_GROUPS, needsKey } from "@veiltext/core";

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

export async function createApp(root, opts = {}) {
  const mode = opts.mode || "web";
  const isExt = mode === "popup" || mode === "float";
  const wasmUrl = opts.wasmUrl || new URL("../core/wasm/veiltext-core.wasm", import.meta.url).href;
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
