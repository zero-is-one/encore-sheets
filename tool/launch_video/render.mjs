// Draws frames of a scene file with a headless browser. Run by build.mjs.
import {spawn} from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {pathToFileURL} from 'node:url';

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

/** BROWSER if set, else Playwright's headless Chromium, else Edge or Chrome. */
function findBrowser() {
  if (process.env.BROWSER) return process.env.BROWSER;
  const home = os.homedir(), env = process.env;
  const roots = [
    env.PLAYWRIGHT_BROWSERS_PATH,
    env.LOCALAPPDATA && path.join(env.LOCALAPPDATA, 'ms-playwright'),
    path.join(home, 'Library/Caches/ms-playwright'),
    path.join(home, '.cache/ms-playwright'),
  ].filter((r) => r && fs.existsSync(r));
  for (const root of roots) {
    for (const dir of fs.readdirSync(root).sort().reverse()) {
      if (!dir.startsWith('chromium_headless_shell-')) continue;
      const exe = fs.readdirSync(path.join(root, dir), {recursive: true})
        .find((f) => /headless[-_]shell(\.exe)?$/.test(f) &&
          fs.statSync(path.join(root, dir, f)).isFile());
      if (exe) return path.join(root, dir, exe);
    }
  }
  const found = [env.ProgramFiles, env['ProgramFiles(x86)'], env.LOCALAPPDATA]
    .filter(Boolean)
    .flatMap((p) => [
      path.join(p, 'Google/Chrome/Application/chrome.exe'),
      path.join(p, 'Microsoft/Edge/Application/msedge.exe'),
    ])
    .concat([
      '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
      '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
      '/usr/bin/google-chrome', '/usr/bin/chromium',
    ])
    .find((f) => fs.existsSync(f));
  if (!found) throw new Error('No Chrome or Edge found. Set BROWSER to its path.');
  return found;
}

/** Draws each frame number in [frames] of [page] to dir/0000.jpg and so on. */
export async function render({page, dir, frames, width, height, workers = 4}) {
  fs.rmSync(dir, {recursive: true, force: true});
  fs.mkdirSync(dir, {recursive: true});
  const exe = findBrowser();
  const share = Math.ceil(frames.length / workers);
  await Promise.all(Array.from({length: workers}, async (_, w) => {
    const mine = frames.slice(w * share, (w + 1) * share);
    if (!mine.length) return;
    const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'launch-video-'));
    const browser = spawn(exe, [
      '--headless=new', '--remote-debugging-port=0',
      `--user-data-dir=${profile}`, '--no-first-run',
      '--allow-file-access-from-files', '--force-color-profile=srgb',
      '--hide-scrollbars', 'about:blank',
    ], {stdio: 'ignore'});
    try {
      await draw(await connect(profile), {page, dir, width, height}, mine);
    } finally {
      browser.kill();
      await wait(500);
      // The browser may hold on to it a little longer; it's only a temp folder.
      try { fs.rmSync(profile, {recursive: true, force: true, maxRetries: 5}); } catch {}
    }
  }));
  const made = fs.readdirSync(dir).length;
  if (made !== frames.length) {
    throw new Error(`Drew ${made} of ${frames.length} frames in ${dir}`);
  }
}

/** Waits for the browser to say which port it took, then for its page. */
async function connect(profile) {
  for (let i = 0; i < 80; i++) {
    await wait(250);
    try {
      const port = fs.readFileSync(path.join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0];
      const pages = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
      const page = pages.find((p) => p.type === 'page');
      if (page) return page.webSocketDebuggerUrl;
    } catch {}
  }
  throw new Error('The browser did not start.');
}

async function draw(url, {page, dir, width, height}, frames) {
  const ws = new WebSocket(url);
  await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = no; });
  const waiting = new Map();
  let id = 0;
  ws.onmessage = (m) => {
    const d = JSON.parse(m.data), w = waiting.get(d.id);
    waiting.delete(d.id);
    const bad = d.error ?? d.result?.exceptionDetails;
    bad ? w?.no(new Error(JSON.stringify(bad))) : w?.ok(d.result);
  };
  ws.onclose = () => waiting.forEach((w) => w.no(new Error('The browser closed.')));
  const send = (method, params = {}) => new Promise((ok, no) => {
    waiting.set(++id, {ok, no});
    ws.send(JSON.stringify({id, method, params}));
  });
  await send('Emulation.setDeviceMetricsOverride', {width, height, deviceScaleFactor: 1, mobile: false});
  await send('Page.navigate', {url: pathToFileURL(page).href});
  await wait(1500);
  for (const f of frames) {
    await send('Runtime.evaluate', {expression: `render(${f})`, awaitPromise: true});
    const shot = await send('Page.captureScreenshot', {format: 'jpeg', quality: 100});
    fs.writeFileSync(path.join(dir, `${String(f).padStart(4, '0')}.jpg`), Buffer.from(shot.data, 'base64'));
  }
  ws.close();
}
