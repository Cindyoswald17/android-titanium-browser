// Nerds Bridge background worker.
// Polls OUT to the user's private relay; executes an allowlist only.
// There is intentionally no eval / arbitrary-script command. Reading,
// interacting and submitting have separate toggles (default off); sensitive
// fields (password/OTP/payment/seed) are blocked inside museAgent itself.
"use strict";

const POLL_MS = 4000;
const LONG_POLL_SECONDS = 20;
const FETCH_TIMEOUT_MS = 25000;
const RESULT_TIMEOUT_MS = 10000;
// Per-command execution timeout. In backgrounded Titanium, chrome.tabs.*
// callbacks can be frozen until the app returns to foreground, so the
// execute() promise may never settle. Without a race timeout that one
// command wedges pollOnce (polling flag stuck true) and its relay status
// stays "delivered" forever. The underlying browser call may still land
// later when the app foregrounds, so the error says so explicitly.
const EXEC_TIMEOUT_MS = 10000;
const EXEC_TIMEOUTS = { screenshot: 20000, inspect_page: 15000, get_page: 15000 };
let polling = false;
let pollTimer = null;
let failStreak = 0;

async function settings() {
  return chrome.storage.local.get({
    relayUrl: "", deviceToken: "", deviceId: "",
    enabled: false, allowRead: false, allowInteract: false, allowSubmit: false,
    lastError: "", lastPoll: 0,
  });
}

// Single exact exception approved by Geral (24 Dec 2026): the OKX Wallet
// home page, whose manual toolbar popup does not trigger in Titanium.
const OKX_HOME_URL = "chrome-extension://mcohilncbfahbmgdjkbpemcciiolgcge/home.html";
function validUrl(url) {
  try {
    const u = new URL(url);
    return (u.protocol === "http:" || u.protocol === "https:") && !u.username && !u.password;
  } catch { return false; }
}
// Open/navigate only: reading/inspecting/screenshot stay http/https-only,
// so the wallet page can be opened for Geral but never read or clicked.
function validOpenUrl(url) {
  return url === OKX_HOME_URL || validUrl(url);
}

function museAgent(action, args) {
  "use strict";
  args = args || {};
  var SENSITIVE = /(pass(word|wd|code)?|otp|one[\s_-]?time|totp|2fa|pin\b|seed|mnemonic|private[\s_-]?key|secret|api[\s_-]?key|access[\s_-]?token|cvv|cvc|card[\s_-]?(number|no)|credit[\s_-]?card|expir|iban|swift|ssn|social[\s_-]?security|\bktp\b|\bnik\b|npwp)/i;
  var RISKY = /(pay|checkout|buy now|purchase|place order|confirm order|delete|remove account|transfer|withdraw|send money|bayar|beli sekarang|hapus|tarik dana|kirim uang)/i;

  function clean(s, n) {
    return String(s == null ? "" : s).replace(/\s+/g, " ").trim().slice(0, n || 160);
  }
  function labelFor(el) {
    var parts = [];
    if (el.getAttribute) {
      parts.push(el.getAttribute("aria-label") || "");
      parts.push(el.getAttribute("placeholder") || "");
      parts.push(el.getAttribute("title") || "");
    }
    if (el.id) {
      var lab = document.querySelector('label[for="' + CSS.escape(el.id) + '"]');
      if (lab) parts.push(lab.innerText || lab.textContent || "");
    }
    var wrap = el.closest ? el.closest("label") : null;
    if (wrap) parts.push(wrap.innerText || wrap.textContent || "");
    parts.push(el.name || "", el.id || "");
    if (el.tagName === "BUTTON" || el.tagName === "A" || el.getAttribute("role") === "button")
      parts.push(el.innerText || el.textContent || el.value || "");
    if (el.tagName === "INPUT" && /^(submit|button|reset)$/i.test(el.type || ""))
      parts.push(el.value || "");
    return clean(parts.filter(Boolean).join(" | "), 200);
  }
  function isSensitive(el) {
    var type = (el.type || "").toLowerCase();
    if (type === "password" || type === "file" || type === "hidden") return true;
    var ac = (el.getAttribute && el.getAttribute("autocomplete")) || "";
    if (/password|one-time-code|cc-|transaction/i.test(ac)) return true;
    return SENSITIVE.test([el.name, el.id, ac, labelFor(el)].join(" "));
  }
  function visible(el) {
    if (!el || el.disabled) return false;
    var r = el.getBoundingClientRect ? el.getBoundingClientRect() : { width: 1, height: 1 };
    var st = window.getComputedStyle ? getComputedStyle(el) : {};
    return r.width > 0 && r.height > 0 && st.visibility !== "hidden" && st.display !== "none";
  }
  function interactive() {
    var nodes = document.querySelectorAll(
      'a[href],button,input,select,textarea,[role="button"],[contenteditable="true"]');
    var out = [];
    for (var i = 0; i < nodes.length && out.length < 150; i++) {
      var el = nodes[i];
      if (!visible(el)) continue;
      el.setAttribute("data-nerds-ref", String(out.length));
      out.push(el);
    }
    return out;
  }
  function describe(el, ref) {
    var d = {
      ref: ref,
      tag: el.tagName.toLowerCase(),
      type: (el.type || "").toLowerCase() || undefined,
      label: labelFor(el),
      name: el.name || undefined,
      placeholder: (el.getAttribute && el.getAttribute("placeholder")) || undefined,
      sensitive: isSensitive(el),
      has_value: !!(el.value && String(el.value).length),
    };
    if (el.tagName === "A" && /^https?:\/\//i.test(el.href || "")) d.href = clean(el.href, 500);
    if (el.type === "checkbox" || el.type === "radio") d.checked = !!el.checked;
    if (el.tagName === "SELECT") {
      d.options = Array.prototype.slice.call(el.options || [], 0, 30).map(function (o) {
        return clean(o.text, 80);
      });
    }
    return d;
  }
  function resolve(target) {
    if (!target || typeof target !== "object") throw new Error("target required");
    var els = interactive();
    var i, el;
    if (Number.isInteger(target.ref)) {
      el = els[target.ref];
      if (!el) throw new Error("ref not found; inspect the page again");
      if (target.expect_label &&
          labelFor(el).toLowerCase().indexOf(clean(target.expect_label, 200).toLowerCase()) < 0)
        throw new Error("page changed since inspect; inspect again before acting");
      return el;
    }
    if (target.selector) {
      try { el = document.querySelector(String(target.selector).slice(0, 200)); }
      catch (e) { throw new Error("invalid selector"); }
      if (!el) throw new Error("selector not found");
      return el;
    }
    var needle = clean(target.text || target.label || target.name || "", 200).toLowerCase();
    if (!needle) throw new Error("target needs ref, selector, text, label or name");
    for (i = 0; i < els.length; i++) {
      el = els[i];
      var hay = [labelFor(el), el.name || "", el.id || "",
        el.innerText || el.textContent || ""].join(" ").toLowerCase();
      if (target.name ? (el.name || "").toLowerCase() === needle : hay.indexOf(needle) >= 0)
        return el;
    }
    throw new Error("element not found: " + needle);
  }
  function fire(el) {
    ["input", "change"].forEach(function (name) {
      el.dispatchEvent(new Event(name, { bubbles: true }));
    });
  }
  function setValue(el, value) {
    if (el.isContentEditable) {
      el.focus(); el.textContent = String(value); fire(el); return;
    }
    if (el.tagName === "SELECT") {
      var want = String(value).toLowerCase(), done = false;
      for (var i = 0; i < el.options.length; i++) {
        if (el.options[i].value.toLowerCase() === want ||
            clean(el.options[i].text, 200).toLowerCase() === want) {
          el.selectedIndex = i; done = true; break;
        }
      }
      if (!done) throw new Error("option not found for select: " + labelFor(el));
      fire(el); return;
    }
    if (el.type === "checkbox" || el.type === "radio") {
      el.checked = value === true || /^(true|yes|1|on)$/i.test(String(value));
      fire(el); return;
    }
    var proto = el.tagName === "TEXTAREA" ? HTMLTextAreaElement.prototype
                                          : HTMLInputElement.prototype;
    var setter = Object.getOwnPropertyDescriptor(proto, "value");
    el.focus();
    if (setter && setter.set) setter.set.call(el, String(value));
    else el.value = String(value);
    fire(el);
  }

  var result;
  if (action === "inspect") {
    var els = interactive();
    result = {
      title: document.title, url: location.href,
      text: clean(document.body ? document.body.innerText : "", 20000),
      elements: els.map(function (el, i) { return describe(el, i); }),
    };
  } else if (action === "click") {
    var elc = resolve(args.target);
    if (isSensitive(elc)) throw new Error("blocked: sensitive element; the user handles it manually");
    var isSubmit = (elc.type || "").toLowerCase() === "submit" ||
      (elc.tagName === "BUTTON" && (!elc.type || elc.type.toLowerCase() === "submit") && !!elc.form);
    if ((isSubmit || RISKY.test(labelFor(elc))) && !args.allow_submit)
      throw new Error("blocked: submit/risky action needs the separate submit switch in the browser");
    elc.scrollIntoView({ block: "center" });
    elc.click();
    result = { clicked: describe(elc, Number(elc.getAttribute("data-nerds-ref")) || 0),
               url: location.href };
  } else if (action === "fill") {
    var fields = args.fields || [];
    if (!fields.length || fields.length > 30) throw new Error("fields must be 1..30");
    var planned = fields.map(function (f) {
      var el = resolve(f.target || f);
      if (isSensitive(el))
        throw new Error("blocked: sensitive field (" + labelFor(el) +
          "); password/OTP/payment/seed fields are never filled — the user types those");
      if (/^(submit|button|reset|image)$/i.test(el.type || "") || el.tagName === "A" ||
          el.tagName === "BUTTON")
        throw new Error("not a fillable field: " + labelFor(el));
      return { el: el, value: f.value };
    });
    planned.forEach(function (p) { setValue(p.el, p.value); });
    result = { filled: planned.length, url: location.href,
               fields: planned.map(function (p) {
                 return describe(p.el, Number(p.el.getAttribute("data-nerds-ref")) || 0);
               }) };
  } else if (action === "submit") {
    if (!args.allow_submit)
      throw new Error("blocked: submit needs the separate submit switch in the browser");
    var elt = resolve(args.target);
    var form = elt.tagName === "FORM" ? elt : elt.form;
    if (!form) throw new Error("no form found for target");
    var inputs = form.querySelectorAll("input,select,textarea");
    for (var j = 0; j < inputs.length; j++) {
      if (isSensitive(inputs[j]))
        throw new Error("blocked: form contains sensitive fields (" + labelFor(inputs[j]) +
          "); review and submit manually");
    }
    if (form.requestSubmit) form.requestSubmit(elt.tagName === "BUTTON" || elt.type === "submit" ? elt : undefined);
    else form.submit();
    result = { submitted: true, url: location.href };
  } else if (action === "scroll") {
    if (args.target) resolve(args.target).scrollIntoView({ block: "center" });
    else window.scrollBy(0, Math.max(-10000, Math.min(10000, Number(args.dy) || 600)));
    result = { scroll_y: Math.round(window.scrollY), url: location.href };
  } else {
    throw new Error("unknown agent action " + action);
  }
  return JSON.stringify(result);
}

async function pickTab(args) {
  let tab;
  if (Number.isInteger(args.tab_id)) tab = await chrome.tabs.get(args.tab_id);
  else [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (!tab) throw new Error("tab not found");
  return tab;
}

async function runAgent(tab, action, agentArgs) {
  if (!validUrl(tab.url || "")) throw new Error("tab is not an http/https page");
  const [injected] = await chrome.scripting.executeScript({
    target: { tabId: tab.id }, func: museAgent, args: [action, agentArgs],
  });
  return JSON.parse(injected.result);
}

function need(cfg, key, label) {
  if (!cfg[key]) throw new Error(label + " is switched off in Nerds Bridge");
}

async function execute(cmd, cfg) {
  const args = cmd.args || {};
  switch (cmd.type) {
    case "open_url": {
      if (!validOpenUrl(args.url)) throw new Error("blocked: only http/https URLs without credentials (or the exact OKX home.html)");
      const tab = await chrome.tabs.create({ url: args.url, active: true });
      return { tab_id: tab.id, url: args.url };
    }
    case "search": {
      const q = String(args.query || "").slice(0, 512);
      if (!q.trim()) throw new Error("empty query");
      const url = "https://www.google.com/search?q=" + encodeURIComponent(q);
      const tab = await chrome.tabs.create({ url, active: true });
      return { tab_id: tab.id, url };
    }
    case "list_tabs": {
      const tabs = await chrome.tabs.query({});
      return { tabs: tabs.map(t => ({ tab_id: t.id, title: t.title || "", url: t.url || "", active: !!t.active })) };
    }
    case "get_page": {
      if (!cfg.allowRead) throw new Error("page reading is switched off in Nerds Bridge");
      let tab;
      if (Number.isInteger(args.tab_id)) tab = await chrome.tabs.get(args.tab_id);
      else [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
      if (!tab || !validUrl(tab.url || "")) throw new Error("tab is not a readable http/https page");
      const [injected] = await chrome.scripting.executeScript({
        target: { tabId: tab.id },
        func: () => ({
          title: document.title,
          url: location.href,
          text: (document.body ? document.body.innerText : "").slice(0, 30000),
        }),
      });
      return injected.result;
    }
    case "navigate": {
      if (!validOpenUrl(args.url)) throw new Error("blocked: only http/https URLs without credentials (or the exact OKX home.html)");
      const tab = await pickTab(args);
      await chrome.tabs.update(tab.id, { url: args.url, active: true });
      return { tab_id: tab.id, url: args.url };
    }
    case "back": { const t = await pickTab(args); await chrome.tabs.goBack(t.id); return { tab_id: t.id }; }
    case "forward": { const t = await pickTab(args); await chrome.tabs.goForward(t.id); return { tab_id: t.id }; }
    case "reload": { const t = await pickTab(args); await chrome.tabs.reload(t.id); return { tab_id: t.id }; }
    case "inspect_page": {
      need(cfg, "allowRead", "page reading");
      return runAgent(await pickTab(args), "inspect", {});
    }
    case "click": {
      need(cfg, "allowInteract", "interacting");
      return runAgent(await pickTab(args), "click",
        { target: args.target, allow_submit: !!cfg.allowSubmit });
    }
    case "fill_form": {
      need(cfg, "allowInteract", "interacting");
      return runAgent(await pickTab(args), "fill", { fields: args.fields });
    }
    case "submit_form": {
      need(cfg, "allowInteract", "interacting");
      need(cfg, "allowSubmit", "submitting");
      return runAgent(await pickTab(args), "submit",
        { target: args.target, allow_submit: true });
    }
    case "scroll": {
      need(cfg, "allowInteract", "interacting");
      return runAgent(await pickTab(args), "scroll",
        { dy: args.dy, target: args.target });
    }
    case "screenshot": {
      need(cfg, "allowRead", "page reading");
      const tab = await pickTab(args);
      if (!validUrl(tab.url || "")) throw new Error("tab is not an http/https page");
      if (!tab.active) await chrome.tabs.update(tab.id, { active: true });
      await new Promise(r => setTimeout(r, 350));
      const dataUrl = await chrome.tabs.captureVisibleTab(tab.windowId,
        { format: "jpeg", quality: 55 });
      return shrinkScreenshot(dataUrl, args.max_width || 720, tab);
    }
    case "close_tab": {
      if (!Number.isInteger(args.tab_id)) throw new Error("tab_id required");
      await chrome.tabs.remove(args.tab_id);
      return { closed: args.tab_id };
    }
    default:
      throw new Error("blocked: unknown command " + cmd.type);
  }
}


async function shrinkScreenshot(dataUrl, maxWidth, tab) {
  const meta = { mime: "image/jpeg", url: tab.url || "", title: tab.title || "" };
  try {
    const blob = await (await fetch(dataUrl)).blob();
    const bmp = await createImageBitmap(blob);
    const scale = Math.min(1, maxWidth / bmp.width);
    const w = Math.max(1, Math.round(bmp.width * scale));
    const h = Math.max(1, Math.round(bmp.height * scale));
    const canvas = new OffscreenCanvas(w, h);
    canvas.getContext("2d").drawImage(bmp, 0, 0, w, h);
    let quality = 0.72, out = null;
    for (let i = 0; i < 5; i++) {
      out = await canvas.convertToBlob({ type: "image/jpeg", quality });
      if (out.size <= 650000) break;
      quality -= 0.15;
    }
    const buf = new Uint8Array(await out.arrayBuffer());
    let bin = "";
    for (let i = 0; i < buf.length; i += 32768)
      bin += String.fromCharCode.apply(null, buf.subarray(i, i + 32768));
    return { ...meta, width: w, height: h, data_base64: btoa(bin) };
  } catch {
    const b64 = dataUrl.split(",")[1] || "";
    if (b64.length > 900000) throw new Error("screenshot too large; lower max_width");
    return { ...meta, data_base64: b64 };
  }
}

async function fetchWithTimeout(url, options, timeoutMs) {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), timeoutMs);
  try {
    return await fetch(url, { ...(options || {}), signal: ctrl.signal });
  } finally {
    clearTimeout(timer);
  }
}

function withTimeout(promise, ms, label) {
  let timer = null;
  const timeout = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error(
      label + " timed out after " + Math.round(ms / 1000) +
      "s; the browser may be frozen in the background and the action may " +
      "still land when it returns to foreground — check before retrying")), ms);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
}

function executeWithTimeout(cmd, cfg) {
  return withTimeout(execute(cmd, cfg),
    EXEC_TIMEOUTS[cmd.type] || EXEC_TIMEOUT_MS, cmd.type);
}

// Results that could not be POSTed are queued in storage and flushed on
// the next poll/alarm wake. The relay never redelivers a "delivered"
// command, so a lost result POST would strand it until expiry.
async function postResult(base, token, commandId, payload) {
  const res = await fetchWithTimeout(base + "/v1/device/commands/" + commandId + "/result", {
    method: "POST",
    headers: { Authorization: "Bearer " + token, "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  }, RESULT_TIMEOUT_MS);
  if (!res.ok) throw new Error("result POST HTTP " + res.status);
}

async function queueResult(commandId, payload) {
  const { pendingResults } = await chrome.storage.local.get({ pendingResults: {} });
  pendingResults[commandId] = payload;
  await chrome.storage.local.set({ pendingResults });
}

async function flushResults(base, token) {
  const { pendingResults } = await chrome.storage.local.get({ pendingResults: {} });
  const ids = Object.keys(pendingResults);
  if (!ids.length) return;
  for (const id of ids) {
    try {
      await postResult(base, token, id, pendingResults[id]);
      delete pendingResults[id];
    } catch { /* keep queued; next poll retries */ }
  }
  await chrome.storage.local.set({ pendingResults });
}

async function deliverResult(base, token, commandId, payload) {
  try {
    await postResult(base, token, commandId, payload);
  } catch {
    try { await queueResult(commandId, payload); } catch { /* storage frozen too */ }
  }
}

function schedulePoll(delayMs) {
  if (pollTimer) clearTimeout(pollTimer);
  pollTimer = setTimeout(() => { pollTimer = null; pollOnce(); }, delayMs);
}

// Two alarms offset by ~15s wake the MV3 service worker roughly every
// 15s in the background (Chrome clamps alarm periods to >=30s each).
// Only create alarms that are missing: re-creating an existing alarm
// resets its schedule, which is what the old code did on every worker
// start, so the wake-up kept getting pushed back.
async function ensureAlarms() {
  try {
    if (!await chrome.alarms.get("nerds-poll"))
      chrome.alarms.create("nerds-poll", { delayInMinutes: 0.5, periodInMinutes: 0.5 });
    if (!await chrome.alarms.get("nerds-poll-offset"))
      chrome.alarms.create("nerds-poll-offset", { delayInMinutes: 0.75, periodInMinutes: 0.5 });
  } catch { /* alarms unavailable: interval + long-poll still run foreground */ }
}

async function pollOnce() {
  if (polling) return;
  polling = true;
  if (pollTimer) { clearTimeout(pollTimer); pollTimer = null; }
  let ok = false;
  let disabled = false;
  try {
    const cfg = await settings();
    if (!cfg.enabled || !cfg.relayUrl || !cfg.deviceToken) { disabled = true; return; }
    const base = cfg.relayUrl.replace(/\/$/, "");
    // Flush any results stranded by an earlier failed POST first,
    // bounded so a dead network cannot delay the poll itself.
    try { await withTimeout(flushResults(base, cfg.deviceToken), RESULT_TIMEOUT_MS, "flushResults"); }
    catch { /* still queued for the next wake */ }
    // Explicit long-poll: relay holds the request up to 20s and wakes it
    // instantly when a command is queued. The abort timeout guarantees a
    // hung fetch can never wedge the polling flag forever.
    const res = await fetchWithTimeout(
      base + "/v1/device/commands?wait=" + LONG_POLL_SECONDS,
      { headers: { Authorization: "Bearer " + cfg.deviceToken } },
      FETCH_TIMEOUT_MS);
    if (res.status === 401) {
      await chrome.storage.local.set({ enabled: false, lastError: "Device token rejected — pair again." });
      disabled = true;
      return;
    }
    if (!res.ok) throw new Error("relay HTTP " + res.status);
    const data = await res.json();
    await chrome.storage.local.set({ lastPoll: Date.now(), lastError: "" });
    // Each command is isolated: a hung execute() times out into an error
    // result, and a failed result POST is queued for the next wake.
    // Neither can block the commands after it or wedge the polling flag.
    for (const cmd of data.commands || []) {
      let payload;
      try { payload = { ok: true, result: await executeWithTimeout(cmd, cfg) }; }
      catch (e) { payload = { ok: false, error: String(e && e.message || e).slice(0, 500) }; }
      await deliverResult(base, cfg.deviceToken, cmd.command_id, payload);
    }
    ok = true;
    failStreak = 0;
  } catch (e) {
    failStreak += 1;
    await chrome.storage.local.set({ lastError: String(e && e.message || e).slice(0, 300) });
  } finally {
    polling = false;
    // Chain the next poll ourselves instead of relying only on
    // setInterval, which dies with the service worker. Success: repoll
    // in 1s so the long-poll heartbeat stays near-continuous. Failure:
    // exponential backoff 5s..60s so a dead relay/network is not hammered.
    // When disabled, alarms still wake us to re-check the toggle.
    if (!disabled)
      schedulePoll(ok ? 1000 : Math.min(60000, 5000 * 2 ** Math.min(failStreak - 1, 4)));
  }
}

chrome.alarms.onAlarm.addListener(a => {
  if (a.name === "nerds-poll" || a.name === "nerds-poll-offset") pollOnce();
});
chrome.runtime.onInstalled.addListener(() => { ensureAlarms(); pollOnce(); });
chrome.runtime.onStartup.addListener(() => { ensureAlarms(); pollOnce(); });
chrome.storage.onChanged.addListener(changes => {
  if (changes.enabled && changes.enabled.newValue) pollOnce();
});
setInterval(pollOnce, POLL_MS);
ensureAlarms();
pollOnce();
