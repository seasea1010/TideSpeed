// Tidespeed Chrome extension: sends browser downloads to the Tidespeed app
// through its native messaging host (com.seasea1010.tidespeed).

const HOST_NAME = 'com.seasea1010.tidespeed';
const DEFAULT_SETTINGS = { capture: true, silent: false };

let port = null;
let portReady = null;
let nextId = 1;
const pending = new Map(); // _id -> {resolve, reject, chunks, total}
const bypassUrls = new Set(); // urls we re-download in Chrome after a failure

async function getSettings() {
  const stored = await chrome.storage.local.get('settings');
  return { ...DEFAULT_SETTINGS, ...(stored.settings ?? {}) };
}

function failAllPending(message) {
  for (const entry of pending.values()) entry.reject(new Error(message));
  pending.clear();
}

function connect() {
  if (port) return portReady;
  port = chrome.runtime.connectNative(HOST_NAME);
  port.onMessage.addListener((message) => {
    const entry = pending.get(message._id);
    if (!entry) return;
    if (message.type === 'chunk') {
      entry.chunks[message.seq] = message.data;
      entry.received += 1;
      if (entry.received === message.total) {
        pending.delete(message._id);
        try {
          const bytes = entry.chunks.flatMap((b64) =>
            [...atob(b64)].map((c) => c.charCodeAt(0)),
          );
          const text = new TextDecoder().decode(new Uint8Array(bytes));
          settle(entry, JSON.parse(text));
        } catch (e) {
          entry.reject(e);
        }
      }
      return;
    }
    if (message.type === 'event') return; // create-panel events; not used here
    pending.delete(message._id);
    settle(entry, message);
  });
  port.onDisconnect.addListener(() => {
    const error = chrome.runtime.lastError?.message ?? 'Tidespeed host disconnected';
    port = null;
    portReady = null;
    failAllPending(error);
  });
  portReady = request('hello', { protocolVersion: 2 }, {}, true).catch((e) => {
    // A failed hello (host not found, old host, ...) must not poison every
    // later call with the same cached rejection: drop the port so the next
    // download reconnects from scratch.
    try {
      port?.disconnect();
    } catch {}
    port = null;
    portReady = null;
    throw e;
  });
  return portReady;
}

function settle(entry, message) {
  if (message.code === 0) entry.resolve(message.data);
  else entry.reject(new Error(message.message ?? `Tidespeed error ${message.code}`));
}

function request(method, params, meta = {}, isHello = false) {
  const id = String(nextId++);
  return new Promise((resolve, reject) => {
    pending.set(id, { resolve, reject, chunks: [], received: 0 });
    try {
      port.postMessage({ _id: id, method, meta, params });
    } catch (e) {
      pending.delete(id);
      reject(e);
    }
    setTimeout(
      () => {
        if (pending.delete(id)) reject(new Error('Tidespeed host timed out'));
      },
      isHello ? 10000 : 30000,
    );
  });
}

async function callHost(method, params, meta = {}) {
  await connect();
  return request(method, params, meta);
}

function toBase64(text) {
  const bytes = new TextEncoder().encode(text);
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary);
}

async function cookieHeader(url) {
  try {
    const cookies = await chrome.cookies.getAll({ url });
    if (!cookies.length) return null;
    return cookies.map((c) => `${c.name}=${c.value}`).join('; ');
  } catch {
    return null;
  }
}

async function sendToTidespeed({ url, filename, referrer }) {
  const settings = await getSettings();
  const header = { 'User-Agent': navigator.userAgent };
  if (referrer) header.Referer = referrer;
  const cookie = await cookieHeader(url);
  if (cookie) header.Cookie = cookie;
  const createTask = {
    req: {
      url,
      extra: { method: 'GET', header, body: '' },
      labels: { 'tidespeed.browserCapture': 'chrome' },
    },
    opts: filename ? { name: filename } : {},
  };
  await callHost('create', toBase64(JSON.stringify(createTask)), {
    silent: settings.silent,
  });
}

function notify(title, message) {
  chrome.notifications.create({
    type: 'basic',
    iconUrl: 'icons/icon-128.png',
    title,
    message,
  });
}

function fileNameOf(path) {
  if (!path) return null;
  const name = path.split(/[\\/]/).pop();
  return name || null;
}

// Capture downloads started in Chrome and hand them to Tidespeed instead.
chrome.downloads.onDeterminingFilename.addListener(async (item, suggest) => {
  const url = item.finalUrl || item.url;
  if (bypassUrls.has(url)) {
    bypassUrls.delete(url);
    suggest();
    return;
  }
  const settings = await getSettings();
  if (!settings.capture || !/^https?:/i.test(url)) {
    suggest();
    return;
  }
  // Take over: cancel Chrome's download, then create the task in Tidespeed.
  try {
    await chrome.downloads.cancel(item.id);
  } catch {
    // Already finished or cancelled; still try to hand it over.
  }
  try {
    await chrome.downloads.erase({ id: item.id });
  } catch {
    // Non-fatal.
  }
  try {
    await sendToTidespeed({
      url,
      filename: fileNameOf(item.filename),
      referrer: item.referrer || null,
    });
  } catch (e) {
    notify('Tidespeedへ送れませんでした', `${e.message}\nChromeでダウンロードし直します。`);
    bypassUrls.add(url);
    await chrome.downloads.download({ url, filename: fileNameOf(item.filename) ?? undefined });
  }
});

chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({
    id: 'tidespeed-download-link',
    title: 'Tidespeedでダウンロード',
    contexts: ['link', 'image', 'video', 'audio'],
  });
  chrome.contextMenus.create({
    id: 'tidespeed-download-page',
    title: 'このページをTidespeedでダウンロード',
    contexts: ['page'],
  });
});

chrome.contextMenus.onClicked.addListener(async (info) => {
  const url = info.linkUrl || info.srcUrl || info.pageUrl;
  if (!url || !/^https?:/i.test(url)) return;
  try {
    await sendToTidespeed({ url, filename: null, referrer: info.pageUrl || null });
  } catch (e) {
    notify('Tidespeedへ送れませんでした', e.message);
  }
});

// Popup <-> background messages.
chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  (async () => {
    try {
      if (message.type === 'ping') {
        const running = await callHost('ping', null);
        sendResponse({ ok: true, running: running === true });
      } else if (message.type === 'wakeup') {
        await callHost('wakeup', null, { silent: false });
        sendResponse({ ok: true });
      } else if (message.type === 'getSettings') {
        sendResponse({ ok: true, settings: await getSettings() });
      } else if (message.type === 'setSettings') {
        const settings = { ...(await getSettings()), ...message.settings };
        await chrome.storage.local.set({ settings });
        sendResponse({ ok: true, settings });
      } else {
        sendResponse({ ok: false, error: 'unknown message' });
      }
    } catch (e) {
      sendResponse({ ok: false, error: e.message });
    }
  })();
  return true;
});
