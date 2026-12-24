"use strict";
const $ = id => document.getElementById(id);
const DEFAULT_RELAY = "https://nerds-browser-relay.vercel.app";
const status = (msg, err) => { $("status").textContent = msg; $("status").className = err ? "err" : ""; };

async function refresh() {
  const cfg = await chrome.storage.local.get({
    relayUrl: DEFAULT_RELAY, deviceId: "", enabled: false, allowRead: false, allowInteract: false, allowSubmit: false, lastError: "", lastPoll: 0,
  });
  $("relay").value = cfg.relayUrl || DEFAULT_RELAY;
  $("grant").addEventListener("click", async () => {
  // Must run directly in the tap gesture; no await before request().
  const granted = await chrome.permissions.request({ origins: ["<all_urls>"] }).catch(() => false);
  status(granted ? "Izin semua situs aktif. Screenshot siap." : "Izin semua situs ditolak.", !granted);
  if (granted) { await chrome.storage.local.set({ allowRead: true, allowInteract: true }); refresh(); }
});

$("enabled").checked = cfg.enabled;
  $("allowRead").checked = cfg.allowRead;
  $("allowInteract").checked = cfg.allowInteract;
  $("allowSubmit").checked = cfg.allowSubmit;
  const allSites = await chrome.permissions.contains({ origins: ["<all_urls>"] }).catch(() => false);
  status((allSites ? "Izin semua situs: AKTIF (screenshot siap)\n" : "Izin semua situs: BELUM — tap tombol hijau\n") + (cfg.deviceId
    ? `Terhubung: ${cfg.deviceId}\nPoll terakhir: ${cfg.lastPoll ? new Date(cfg.lastPoll).toLocaleTimeString() : "-"}${cfg.lastError ? "\n" + cfg.lastError : ""}`
    : "Belum terhubung. Minta kode pairing ke Muse, lalu tempel di atas."), !!cfg.lastError);
}

$("pair").addEventListener("click", async () => {
  const relayUrl = $("relay").value.trim().replace(/\/$/, "");
  const code = $("code").value.trim();
  let origin;
  try {
    const u = new URL(relayUrl);
    if (u.protocol !== "https:") throw new Error("Relay wajib https");
    origin = u.origin + "/*";
  } catch (e) { return status(String(e.message || e), true); }
  // Host access only to the user's own relay origin, asked explicitly.
  const granted = await chrome.permissions.request({ origins: [origin] });
  if (!granted) return status("Izin akses ke relay ditolak.", true);
  try {
    const res = await fetch(relayUrl + "/v1/pair", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ code, device_name: "Titanium Browser (Nerds)", platform: "extension-titanium" }),
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || ("HTTP " + res.status));
    const pageGranted = await chrome.permissions.request({ origins: ["<all_urls>"] }).catch(() => false);
    await chrome.storage.local.set({
      relayUrl, deviceId: data.device_id, deviceToken: data.device_token,
      enabled: true, allowRead: !!pageGranted, allowInteract: !!pageGranted,
      allowSubmit: false, lastError: "",
    });
    $("code").value = "";
    status("Berhasil pairing: " + data.device_id);
    refresh();
  } catch (e) { status(String(e.message || e), true); }
});

$("enabled").addEventListener("change", async e => {
  await chrome.storage.local.set({ enabled: e.target.checked });
  refresh();
});

$("allowRead").addEventListener("change", async e => {
  if (e.target.checked) {
    // Reading page text needs host access; ask explicitly, separately.
    const granted = await chrome.permissions.request({ origins: ["<all_urls>"] });
    if (!granted) { e.target.checked = false; return status("Izin baca halaman ditolak.", true); }
  }
  await chrome.storage.local.set({ allowRead: e.target.checked });
  refresh();
});

async function hostPermission(checkbox) {
  if (!checkbox.checked) return true;
  const granted = await chrome.permissions.request({ origins: ["<all_urls>"] });
  if (!granted) { checkbox.checked = false; status("Izin akses halaman ditolak.", true); }
  return granted;
}

$("allowInteract").addEventListener("change", async e => {
  if (await hostPermission(e.target))
    await chrome.storage.local.set({ allowInteract: e.target.checked });
  refresh();
});

$("allowSubmit").addEventListener("change", async e => {
  await chrome.storage.local.set({ allowSubmit: e.target.checked });
  refresh();
});

$("disconnect").addEventListener("click", async () => {
  const cfg = await chrome.storage.local.get({ relayUrl: DEFAULT_RELAY, deviceToken: "" });
  if (cfg.relayUrl && cfg.deviceToken) {
    try {
      await fetch(cfg.relayUrl + "/v1/device/revoke", {
        method: "POST", headers: { Authorization: "Bearer " + cfg.deviceToken },
      });
    } catch { /* local wipe still happens */ }
  }
  await chrome.storage.local.set({ deviceToken: "", deviceId: "", enabled: false, allowRead: false, allowInteract: false, allowSubmit: false });
  status("Terputus. Token dicabut.");
  refresh();
});

refresh();
