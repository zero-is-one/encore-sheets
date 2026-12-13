/* Shared state, reader backdrop and helpers for the Ensemble mockups.
   Each concept page calls init(meta, hooks): hooks.ui() returns the HTML
   drawn over the reader, hooks.click(key, el) handles [data-k] taps. */

const CONCEPTS = [
  ['1-three-doors.html', '1 · Three doors'],
  ['2-nearby.html', '2 · Nearby sessions'],
  ['3-stand-map.html', '3 · Stand map'],
  ['4-session-pill.html', '4 · Session pill'],
  ['5-leader-decides.html', '5 · Leader decides'],
];
const SAMPLE_PEERS = [
  { name: 'Cello · iPad', page: 3, portrait: true },
  { name: 'Viola · Tab S9', page: 3, portrait: true },
  { name: 'Piano · iPad Pro', page: 3, portrait: false, wants: 'Clair de Lune' },
  { name: 'Ana’s Surface', page: 3, portrait: false },
];

const S = {
  role: null,          // null | 'lead' | 'follow' | 'remote'
  open: true,          // the Ensemble screen is open over the reader
  view: 'home',        // free for each concept
  code: 'K7QM',
  peers: [],
  pages: true, scores: true,  // what followers follow
  spread: false, rightPage: true,
  missing: false,      // following: the leader is on a score not here
  cameraOff: false,
  portrait: false,
  toast: null,
};
let H = {};
let META = {};

function init(meta, hooks) {
  META = meta; H = hooks;
  const here = location.pathname.split('/').pop();
  document.getElementById('intro').innerHTML = `
    <nav><a href="index.html">All five</a>${CONCEPTS.map(([f, t]) => `<a href="${f}" class="${f === here ? 'here' : ''}">${t}</a>`).join('')}</nav>
    <div class="num">${meta.num}</div><h1>${meta.title}</h1><p>${meta.desc}</p>
    <ol>${meta.steps.map((s) => `<li>${s}</li>`).join('')}</ol>`;
  document.addEventListener('click', onClick);
  render();
}

function mockbar() {
  const lead = S.role === 'lead' || S.role === 'remote';
  return `
    <span>Device</span>
    <button data-k="m-orient" class="${S.portrait ? '' : 'on'}">Landscape</button>
    <button data-k="m-orient" class="${S.portrait ? 'on' : ''}">Portrait</button>
    <span style="margin-left:10px">Simulate</span>
    <button data-k="m-peer" ${lead && S.peers.length < SAMPLE_PEERS.length ? '' : 'disabled'}><i class="ti ti-user-plus"></i> A device joins</button>
    <button data-k="m-missing" ${S.role === 'follow' ? '' : 'disabled'}><i class="ti ti-file-unknown"></i> Leader opens a score not here</button>
    <button data-k="m-camera" ${S.role ? 'disabled' : ''} class="${S.cameraOff ? 'on' : ''}"><i class="ti ti-camera-off"></i> Camera refused</button>
    <span class="sp"></span>
    <button data-k="m-reset"><i class="ti ti-refresh"></i> Start over</button>`;
}

function readerTopbar(extra = '') {
  return `<div class="topbar">
    <div class="side"><button class="pill"><i class="ti ti-chevron-left"></i></button><button class="pill lbl"><i class="ti ti-books"></i><span>Library</span></button></div>
    <div class="t"><b>Clair de Lune</b><span>Debussy · page 3 of 6</span></div>
    <div class="side end">${extra}<button class="pill lbl"><i class="ti ti-pencil"></i><span>Annotate</span></button><button class="pill lbl ${S.open ? 'on' : ''}" data-k="open"><i class="ti ti-tools"></i><span>Tools</span></button></div>
  </div>`;
}

function sheetSVG() {
  let s = '';
  for (let sys = 0; sys < 8; sys++) {
    const y0 = 110 + sys * 88;
    for (let l = 0; l < 5; l++) s += `<line x1="50" x2="560" y1="${y0 + l * 7}" y2="${y0 + l * 7}" stroke="#222" stroke-width=".8"/>`;
    for (let n = 0; n < 14; n++) {
      const x = 90 + n * 33, y = y0 + ((n * 7 + sys * 3) % 9) * 3.5;
      s += `<ellipse cx="${x}" cy="${y}" rx="4.4" ry="3.3" fill="#222" transform="rotate(-20 ${x} ${y})"/><line x1="${x + 4}" x2="${x + 4}" y1="${y}" y2="${y - 24}" stroke="#222" stroke-width=".9"/>`;
    }
    for (const x of [50, 220, 390, 560]) s += `<line x1="${x}" x2="${x}" y1="${y0}" y2="${y0 + 28}" stroke="#222" stroke-width="1"/>`;
  }
  return `<svg viewBox="0 0 600 848"><text x="300" y="60" text-anchor="middle" font-family="Georgia" font-size="22" fill="#222">Clair de Lune</text><text x="540" y="86" text-anchor="end" font-family="Georgia" font-size="11" fill="#444">C. Debussy</text>${s}<text x="300" y="830" text-anchor="middle" font-family="Georgia" font-size="11" fill="#666">3</text></svg>`;
}

/* A made-up QR-like pattern: original, not a real QR encoder. */
function qrSVG(seed = 7) {
  let r = '', x = seed;
  const rnd = () => ((x = (x * 9301 + 49297) % 233280) / 233280);
  for (let i = 0; i < 21; i++) for (let j = 0; j < 21; j++) {
    const finder = (i < 7 && j < 7) || (i < 7 && j > 13) || (i > 13 && j < 7);
    if (finder) {
      const a = i % 14, b = j % 14, ring = Math.max(Math.abs(a - 3), Math.abs(b - 3));
      if (ring === 3 || ring <= 1) r += `<rect x="${j}" y="${i}" width="1" height="1"/>`;
    } else if (rnd() > .52) r += `<rect x="${j}" y="${i}" width="1" height="1"/>`;
  }
  return `<svg viewBox="0 0 21 21" fill="#111">${r}</svg>`;
}

function sw(on, key, data = '') { return `<button class="sw ${on ? 'on' : ''}" data-k="${key}" ${data}></button>`; }
function devIcon(p) { return `<i class="ti ${p.portrait ? 'ti-device-tablet' : 'ti-device-ipad-horizontal'}"></i>`; }
function followText() {
  if (S.pages && S.scores) return 'Pages and scores';
  if (S.pages) return 'Page turns only';
  if (S.scores) return 'Score changes only';
  return 'Nothing (just connected)';
}

function toast(msg) { S.toast = msg; render(); clearTimeout(toast.t); toast.t = setTimeout(() => { S.toast = null; render(); }, 2200); }

function render() {
  document.getElementById('mockbar').innerHTML = mockbar();
  const t = document.getElementById('tablet');
  t.className = 'tablet' + (S.portrait ? ' portrait' : '');
  t.innerHTML = ((H.backdrop && H.backdrop()) || `${readerTopbar(H.topbarExtra ? H.topbarExtra() : '')}<div class="stage"><div class="sheet">${sheetSVG()}</div></div>`)
    + (H.ui ? H.ui() : '')
    + (S.toast ? `<div class="toast"><i class="ti ti-info-circle" style="color:var(--amber)"></i>${S.toast}</div>` : '');
  if (H.after) H.after();
}

function onClick(ev) {
  const el = ev.target.closest('[data-k]');
  if (!el) return;
  const k = el.dataset.k;
  if (H.click && H.click(k, el) === true) return;
  switch (k) {
    case 'm-orient': S.portrait = !S.portrait; break;
    case 'm-peer': S.peers.push({ ...SAMPLE_PEERS[S.peers.length] }); if (H.onPeer) H.onPeer(); break;
    case 'm-missing': S.missing = true; S.open = true; if (H.onMissing) H.onMissing(); break;
    case 'm-camera': S.cameraOff = !S.cameraOff; break;
    case 'm-reset': location.reload(); return;
    case 'open': S.open = !S.open; break;
    case 'close': S.open = false; break;
    case 'send-copy': { const p = S.peers[+el.dataset.i]; delete p.wants; toast(`Copy of Clair de Lune sent to ${p.name}`); return; }
    case 'ask-copy': S.missing = false; toast('Asked the leader for a copy'); return;
    default: return;
  }
  render();
}

/* The remote control screen (this device leads without a score). */
function remoteBackdrop() {
  const devs = S.peers.length ? S.peers.map((p) => `<div class="pill" style="height:44px">${devIcon(p)}<span>${p.name}</span><span style="color:var(--w45)">p.${p.page}</span></div>`).join('')
    : `<span class="hint">No devices yet: join ${S.code} from each one</span>`;
  return `<div class="topbar"><div class="side"><button class="pill" data-k="end"><i class="ti ti-x"></i><span>End</span></button></div>
    <div class="t"><b>Remote control</b><span>Session ${S.code} · ${S.peers.length} following</span></div>
    <div class="side end"><button class="pill lbl ${S.open ? 'on' : ''}" data-k="open"><i class="ti ti-users"></i><span>Session</span></button></div></div>
    <div class="stage" style="flex-direction:column;gap:28px">
      <div style="font:600 26px var(--serif)">Clair de Lune <span style="color:var(--w45);font:500 15px var(--sans)">page 3</span></div>
      <div style="display:grid;grid-template-columns:repeat(3,110px);gap:12px">
        <span></span><button class="btn" style="height:90px"><i class="ti ti-chevron-up" style="font-size:30px"></i></button><span></span>
        <button class="btn" style="height:110px"><i class="ti ti-chevron-left" style="font-size:36px"></i></button>
        <button class="btn" style="height:110px"><i class="ti ti-hash" style="font-size:26px"></i></button>
        <button class="btn amber" style="height:110px"><i class="ti ti-chevron-right" style="font-size:36px"></i></button>
        <span></span><button class="btn" style="height:90px"><i class="ti ti-chevron-down" style="font-size:30px"></i></button><span></span>
      </div>
      <button class="btn"><i class="ti ti-music"></i>Scores</button>
      <div style="display:flex;gap:8px;flex-wrap:wrap;justify-content:center">${devs}</div>
    </div>`;
}

/* Which side of the leader's tablet this one sits on, as a picture. */
function sidePicker(leader, key = 'side') {
  const t = (mine, lbl) => `<div style="flex:1;height:56px;border-radius:8px;display:grid;place-items:center;font-size:12px;font-weight:600;${mine ? 'background:var(--amber-soft);color:var(--amber);border:2px solid var(--amber)' : 'background:var(--w06);color:var(--w45);border:2px solid transparent'}">${lbl}</div>`;
  const opt = (right) => {
    const on = S.rightPage === right;
    return `<button data-k="${key}" data-r="${right ? 1 : 0}" style="flex:1;opacity:${on ? 1 : .45}"><div style="display:flex;gap:4px">${right ? t(false, leader) + t(true, 'This tablet') : t(true, 'This tablet') + t(false, leader)}</div><div class="hint center" style="margin-top:4px">${right ? 'I’m on the right' : 'I’m on the left'}</div></button>`;
  };
  return `<div style="display:flex;gap:12px;width:100%">${opt(false)}${opt(true)}</div>`;
}
