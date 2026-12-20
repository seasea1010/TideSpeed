const statusEl = document.getElementById('status');
const captureEl = document.getElementById('capture');
const silentEl = document.getElementById('silent');
const openEl = document.getElementById('open');

async function send(message) {
  return chrome.runtime.sendMessage(message);
}

async function refresh() {
  const settings = await send({ type: 'getSettings' });
  if (settings.ok) {
    captureEl.checked = settings.settings.capture;
    silentEl.checked = settings.settings.silent;
  }
  const ping = await send({ type: 'ping' });
  if (ping.ok && ping.running) {
    statusEl.textContent = 'Tidespeedに接続しています';
  } else if (ping.ok) {
    statusEl.textContent = 'Tidespeedは起動していません（ダウンロード時に起動します）';
  } else {
    statusEl.textContent = `接続できません: ${ping.error}`;
  }
}

captureEl.addEventListener('change', async () => {
  await send({ type: 'setSettings', settings: { capture: captureEl.checked } });
});
silentEl.addEventListener('change', async () => {
  await send({ type: 'setSettings', settings: { silent: silentEl.checked } });
});
openEl.addEventListener('click', async () => {
  statusEl.textContent = 'Tidespeedを起動しています…';
  const result = await send({ type: 'wakeup' });
  statusEl.textContent = result.ok ? 'Tidespeedを開きました' : `起動できません: ${result.error}`;
  if (result.ok) window.close();
});

refresh();
