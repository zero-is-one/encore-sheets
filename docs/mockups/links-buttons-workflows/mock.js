/* Shared score, state and widgets for the Links & Buttons workflow mockups.
   In all five, a link is just a button whose action is "go somewhere": one
   chip look, one settings card, one list. Each concept page only changes
   how you add and edit them (its hooks, H). */

const COLORS = ['#f5b841', '#38bdf8', '#34d399', '#fb7185', '#a78bfa'];

/* Every action, jumps first. A jump has `land`: 'tap' (you show where it
   lands) or 'top' (D.C.: top of page 1, no second tap). "Go to page" and
   "any place" links are one action here: Go to. */
const ACTIONS = [
  { id: 'repeat', g: 'jump', icon: 'ti-repeat', label: 'Repeat', hint: 'Back to the start-repeat you tap', land: 'tap', words: 'repeat back again' },
  { id: 'ds', g: 'jump', icon: 'ti-arrow-back-up', label: 'D.S.', hint: 'Back to the sign you tap', land: 'tap', words: 'ds dal segno sign' },
  { id: 'dc', g: 'jump', icon: 'ti-arrow-bar-to-up', label: 'D.C.', hint: 'Back to the top of page 1', land: 'top', words: 'dc da capo top beginning' },
  { id: 'coda', g: 'jump', icon: 'ti-arrow-forward-up', label: 'To Coda', hint: 'On to the coda you tap', land: 'tap', words: 'coda' },
  { id: 'goto', g: 'jump', icon: 'ti-arrow-right', label: 'Go to', hint: 'Any place or page you tap', land: 'tap', words: 'go to jump page place link' },
  { id: 'metronome', g: 'do', icon: 'ti-metronome', label: 'Metronome', hint: 'Start or stop it', words: 'metronome click' },
  { id: 'tempo', g: 'do', icon: 'ti-gauge', label: 'Tempo', hint: 'Set the metronome', value: '96', unit: '♩ =', words: 'tempo bpm speed' },
  { id: 'pitch', g: 'do', icon: 'ti-music', label: 'Note', hint: 'Sound a tuning note', value: 'A4', words: 'note pitch tune tuning' },
  { id: 'audio', g: 'do', icon: 'ti-player-play', label: 'Play track', hint: 'Start or stop the practice track', words: 'play track audio recording' },
  { id: 'audioFrom', g: 'do', icon: 'ti-player-skip-forward', label: 'Play from', hint: 'Start the track at a time', value: '1:12', unit: 'at', words: 'play from time seek' },
  { id: 'audioPlayer', g: 'do', icon: 'ti-headphones', label: 'Track player', hint: 'Show the player', words: 'player track' },
  { id: 'autoscroll', g: 'do', icon: 'ti-arrow-autofit-down', label: 'Autoscroll', hint: 'Start or stop scrolling', words: 'scroll autoscroll' },
  { id: 'halfForward', g: 'do', icon: 'ti-arrow-bar-down', label: 'Half page', hint: 'Turn half a page', words: 'half page turn' },
  { id: 'scoreEnd', g: 'do', icon: 'ti-chevrons-down', label: 'Last page', hint: 'Go to the last page', words: 'last end' },
  { id: 'nextPiece', g: 'do', icon: 'ti-player-track-next', label: 'Next piece', hint: 'Next in the setlist', words: 'next piece setlist' },
  { id: 'previousPiece', g: 'do', icon: 'ti-player-track-prev', label: 'Previous piece', hint: 'Previous in the setlist', words: 'previous piece setlist' },
  { id: 'openScore', g: 'do', icon: 'ti-music-share', label: 'Open score', hint: 'Open another score', value: 'Ballad No. 2', words: 'open score' },
  { id: 'website', g: 'do', icon: 'ti-world', label: 'Website', hint: 'Open a web page', value: 'example.com/notes', words: 'web url website internet' },
  { id: 'file', g: 'do', icon: 'ti-file-symlink', label: 'File', hint: 'Open a file', value: 'Lyrics.pdf', words: 'file pdf document' },
  { id: 'midi', g: 'do', icon: 'ti-piano', label: 'MIDI', hint: 'Send MIDI messages', value: 'Program 12', words: 'midi program' },
  { id: 'details', g: 'do', icon: 'ti-info-circle', label: 'Score details', hint: 'Show the score’s details', words: 'details info' },
];
const act = (id) => ACTIONS.find((a) => a.id === id);
const isJump = (m) => act(m.a).g === 'jump';
const PAGES = 3;

/* ---------- State ---------- */
const S = { page: 0, marks: [], sel: null, mode: 'edit', undo: [], back: null, placing: null, cardPick: false, dot: null, portrait: false };
let H = {};
let nextId = 1;

function mark(a, page, x, y, extra = {}) {
  const m = { id: nextId++, a, page, x, y, label: '', size: 'm', to: null, value: act(a).value ?? '', color: COLORS[S.marks.length % COLORS.length], ...extra };
  if (act(a).land === 'top') m.to = { page: 0, x: 0.5, y: 0.05 };
  return m;
}
function sampleMarks() {
  return [
    mark('tempo', 0, 0.2, 0.135, { color: COLORS[1] }),
    mark('repeat', 1, 0.9, 0.41, { color: COLORS[0], to: { page: 0, x: 0.31, y: 0.515 } }),
  ];
}
const byId = (id) => S.marks.find((m) => m.id === +id);
const sel = () => byId(S.sel);
const jumpNo = (m) => S.marks.filter(isJump).indexOf(m) + 1;
function nameOf(m) {
  if (m.label) return m.label;
  const a = act(m.a);
  return a.unit ? `${a.unit} ${m.value}` : a.label;
}
function routeOf(m) {
  if (!isJump(m)) return act(m.a).hint;
  if (!m.to) return 'Not landed yet';
  return `p.${m.page + 1} → p.${m.to.page + 1}`;
}

/* ---------- Undo ---------- */
function snap() { S.undo.push(JSON.stringify(S.marks)); }
function undo() {
  if (!S.undo.length) return;
  S.marks = JSON.parse(S.undo.pop());
  S.placing = null;
  if (!sel()) S.sel = null;
  render();
}

/* ---------- Adding, landing, deleting ---------- */
/* Adds action [a] at a spot. A jump that needs a landing goes straight on
   to asking for it (S.placing). */
function create(a, page, x, y) {
  snap();
  const m = mark(a, page, x, y);
  S.marks.push(m);
  S.sel = m.id;
  S.dot = null;
  S.cardPick = false;
  if (act(a).land === 'tap') S.placing = { m: m.id };
  H.created?.(m);
  render();
  return m;
}
function setLanding(page, x, y) {
  const m = byId(S.placing.m);
  m.to = { page, x, y };
  S.placing = null;
  H.landed?.(m);
  toast(`<i class="ti ti-check" style="color:var(--emerald)"></i> ${nameOf(m)} lands on page ${page + 1}`);
  render();
}
function relandSel() {
  const m = sel();
  if (!m) return;
  snap();
  if (act(m.a).land === 'top') { m.to = { page: 0, x: 0.5, y: 0.05 }; render(); return; }
  S.placing = { m: m.id };
  render();
}
function changeAction(m, a) {
  snap();
  const was = isJump(m);
  m.a = a;
  m.value = act(a).value ?? '';
  S.cardPick = false;
  if (act(a).land === 'top') m.to = { page: 0, x: 0.5, y: 0.05 };
  else if (act(a).land === 'tap' && !m.to) S.placing = { m: m.id };
  else if (!isJump(m)) m.to = null;
  if (!was && isJump(m) && m.to) toast('Still lands where it did. Choose again if needed.');
  if (m.page !== S.page && !(m.to && m.to.page === S.page)) S.page = m.page;
  render();
}
function del(m) {
  snap();
  S.marks = S.marks.filter((x) => x !== m);
  S.sel = null;
  S.placing = null;
  render();
}

/* ---------- Playing: a tap runs the mark ---------- */
function run(m) {
  if (isJump(m)) {
    if (!m.to) return;
    S.back = { page: S.page, name: nameOf(m) };
    S.page = m.to.page;
    render();
    const el = document.querySelector(`.land[data-id="${m.id}"]`);
    el?.classList.add('flash');
    setTimeout(() => el?.classList.remove('flash'), 1400);
    return;
  }
  toast(`<i class="ti ${act(m.a).icon}" style="color:var(--sky)"></i> ${nameOf(m)}${m.value && !act(m.a).unit ? ` · ${m.value}` : ''}`);
}

/* ---------- Page geometry ---------- */
function pointToSheet(cx, cy) {
  const r = document.getElementById('sheet').getBoundingClientRect();
  const x = (cx - r.left) / r.width, y = (cy - r.top) / r.height;
  if (x < 0 || x > 1 || y < 0 || y > 1) return null;
  return { page: S.page, x, y };
}
/* A sheet fraction as a point in the tablet (for anchoring popovers). */
function sheetToTablet(x, y) {
  const r = document.getElementById('sheet').getBoundingClientRect();
  const t = document.getElementById('tablet').getBoundingClientRect();
  return { x: r.left - t.left + x * r.width, y: r.top - t.top + y * r.height, w: t.width, h: t.height };
}

/* ---------- Drawing the score ---------- */
function hash(...n) { let h = 7; for (const v of n) h = (h * 31 + v * 17 + 11) % 997; return h; }
function startRepeat(x, y) {
  return `<rect x="${x}" y="${y}" width="4" height="88" fill="#222"/><line x1="${x + 8}" x2="${x + 8}" y1="${y}" y2="${y + 88}" stroke="#222"/>` +
    [12, 20, 68, 76].map((d) => `<circle cx="${x + 14}" cy="${y + d}" r="2.2" fill="#222"/>`).join('');
}
function endRepeat(x, y) {
  return `<rect x="${x - 4}" y="${y}" width="4" height="88" fill="#222"/><line x1="${x - 8}" x2="${x - 8}" y1="${y}" y2="${y + 88}" stroke="#222"/>` +
    [12, 20, 68, 76].map((d) => `<circle cx="${x - 14}" cy="${y + d}" r="2.2" fill="#222"/>`).join('');
}
const segno = (x, y) => `<g transform="translate(${x - 7} ${y - 10})" stroke="#222" stroke-width="2.2" fill="none"><path d="M11 3 C3 1 2 9 7 10 C12 11 12 19 3 17"/><line x1="2" y1="19" x2="13" y2="1" stroke-width="1.4"/><circle cx="2.5" cy="7" r="1.6" fill="#222" stroke="none"/><circle cx="12" cy="13" r="1.6" fill="#222" stroke="none"/></g>`;
const coda = (x, y) => `<g stroke="#222" stroke-width="1.8" fill="none"><ellipse cx="${x}" cy="${y}" rx="6" ry="7.5"/><line x1="${x - 11}" x2="${x + 11}" y1="${y}" y2="${y}"/><line x1="${x}" x2="${x}" y1="${y - 12}" y2="${y + 12}"/></g>`;
const text = (x, y, t, o = '') => `<text x="${x}" y="${y}" font-family="Georgia,serif" fill="#222" ${o}>${t}</text>`;

function sheetSVG(p) {
  const top = p === 0 ? 170 : 90;
  let s = '<rect width="600" height="848" fill="#fdfcf8"/>';
  if (p === 0) {
    s += text(300, 72, 'Harbor Lights Waltz', 'text-anchor="middle" font-size="28"');
    s += text(560, 108, 'E. Marlow', 'text-anchor="end" font-size="12" fill="#444"');
    s += text(48, 150, '♩ = 96  Gently', 'font-size="13" font-weight="bold"');
  }
  for (let i = 0; i < 5; i++) {
    const y = top + i * 140;
    for (const st of [0, 56]) for (let l = 0; l < 5; l++) s += `<line x1="40" x2="560" y1="${y + st + l * 8}" y2="${y + st + l * 8}" stroke="#444" stroke-width=".8"/>`;
    for (const bx of [40, 170, 300, 430, 560]) s += `<line x1="${bx}" x2="${bx}" y1="${y}" y2="${y + 88}" stroke="#333" stroke-width="1"/>`;
    for (let b = 0; b < 4; b++) {
      for (let n = 0; n < 3; n++) {
        for (const st of [0, 56]) {
          const h = hash(p, i, b, n, st);
          const cx = 40 + b * 130 + 30 + n * 36, cy = y + st + 30 - (h % 8) * 4;
          s += `<ellipse cx="${cx}" cy="${cy}" rx="5" ry="3.8" transform="rotate(-20 ${cx} ${cy})" fill="#222"/>`;
          s += st ? `<line x1="${cx - 4.6}" x2="${cx - 4.6}" y1="${cy}" y2="${cy + 24}" stroke="#222"/>` : `<line x1="${cx + 4.6}" x2="${cx + 4.6}" y1="${cy}" y2="${cy - 24}" stroke="#222"/>`;
        }
      }
    }
  }
  if (p === 0) s += startRepeat(170, 450);
  if (p === 1) {
    s += segno(305, 210);
    s += endRepeat(560, 370);
    s += text(452, 640, 'To Coda', 'font-size="13" font-style="italic" text-anchor="end"') + coda(466, 636);
  }
  if (p === 2) {
    s += text(556, 220, 'D.S. al Coda', 'font-size="13" font-style="italic" text-anchor="end"');
    s += coda(56, 492);
    s += text(560, 820, 'Fine', 'font-size="12" font-style="italic" text-anchor="end"');
  }
  return s;
}
function thumb(p) { return `<svg viewBox="0 0 600 848">${sheetSVG(p)}</svg>`; }

/* ---------- Shared pieces of UI ---------- */
function chipHTML(m) {
  const a = act(m.a);
  const n = isJump(m) ? `<i class="n">${jumpNo(m)}</i>` : '';
  const cls = ['chip', m.size === 'm' ? '' : m.size, S.sel === m.id ? 'sel' : ''].join(' ');
  return `<button class="${cls}" data-id="${m.id}" style="left:${m.x * 100}%;top:${m.y * 100}%;--c:${m.color}">${n}<i class="ti ${a.icon}"></i>${nameOf(m)}</button>`;
}
function landHTML(m) {
  const show = S.sel === m.id ? 'show' : '';
  return `<span class="land ${show}" data-id="${m.id}" style="left:${m.to.x * 100}%;top:${m.to.y * 100}%;--c:${m.color}"><i class="ti ti-flag-3"></i>${jumpNo(m)} lands</span>`;
}
function stripHTML() {
  let s = '<div class="strip">';
  for (let p = 0; p < PAGES; p++) s += `<button data-k="goto" data-p="${p}" class="${p === S.page ? 'on' : ''}">${thumb(p)}<span>${p + 1}</span></button>`;
  return s + '</div>';
}
/* All actions: "Go somewhere" (jumps) then "Do something". [k] is the
   data-k each one sends, with its id in data-a. */
function pickerHTML(k, current, { jumpsTitle = 'Go somewhere', doTitle = 'Do something' } = {}) {
  const jumps = ACTIONS.filter((a) => a.g === 'jump');
  const dos = ACTIONS.filter((a) => a.g !== 'jump');
  return `<div class="eyebrow">${jumpsTitle}</div><div class="jumps">${jumps.map((a) => `<button data-k="${k}" data-a="${a.id}" class="${a.id === current ? 'on' : ''}" title="${a.hint}"><i class="ti ${a.icon}"></i>${a.label}</button>`).join('')}</div>` +
    `<div class="eyebrow">${doTitle}</div><div class="tiles">${dos.map((a) => `<button data-k="${k}" data-a="${a.id}" class="${a.id === current ? 'on' : ''}" title="${a.hint}"><i class="ti ${a.icon}"></i>${a.label}</button>`).join('')}</div>`;
}
/* The one settings card every mark gets. */
function cardHTML(m, { extraFoot = '' } = {}) {
  const a = act(m.a);
  let what;
  if (isJump(m)) what = m.to ? `Lands on page ${m.to.page + 1}${a.land === 'top' ? ', at the top' : ''}` : 'Tap where it lands';
  else what = a.hint;
  let s = `<div class="card" style="--c:${m.color}">`;
  s += `<div class="top"><div class="field"><i class="ti ti-tag"></i><input data-in="label" value="${m.label}" placeholder="${nameOf({ ...m, label: '' })}"></div></div>`;
  s += `<div class="eyebrow">When tapped</div><div class="what"><i class="ti ${a.icon}"></i><div class="tx">${isJump(m) ? `${a.label}` : a.label}<small>${what}</small></div><button data-k="change">${S.cardPick ? 'Close' : 'Change'}</button></div>`;
  if (S.cardPick) s += `<div style="margin-top:8px">${pickerHTML('repick', m.a)}</div>`;
  if (isJump(m) && a.land === 'tap') s += `<button class="btn wide" style="margin-top:8px" data-k="reland"><i class="ti ti-target-arrow"></i>${m.to ? 'Choose where it lands again' : 'Choose where it lands'}</button>`;
  if (a.value) s += `<div class="field" style="margin-top:8px"><span class="hint">${a.unit ?? a.label}</span><input data-in="value" value="${m.value}"></div>`;
  s += `<div class="two"><div><div class="eyebrow">Color</div><div class="swatches">${COLORS.map((c, i) => `<button class="swatch ${c === m.color ? 'on' : ''}" style="--c:${c}" data-k="color" data-i="${i}"></button>`).join('')}</div></div>`;
  s += `<div><div class="eyebrow">Size</div><div class="seg">${['s', 'm', 'l'].map((z) => `<button data-k="size" data-s="${z}" class="${m.size === z ? 'on' : ''}">${z.toUpperCase()}</button>`).join('')}</div></div></div>`;
  s += `<div class="foot"><button class="btn danger" data-k="del"><i class="ti ti-trash"></i>Delete</button><span class="sp"></span>${extraFoot}</div></div>`;
  return s;
}
/* Every mark in the score, by page. Rows send data-k="open". */
function listHTML() {
  if (!S.marks.length) return '<div class="hint" style="padding:10px 4px">Nothing yet.</div>';
  let s = '<div class="list">';
  for (let p = 0; p < PAGES; p++) {
    const ms = S.marks.filter((m) => m.page === p);
    if (!ms.length) continue;
    s += `<div class="pg">PAGE ${p + 1}</div>`;
    for (const m of ms) {
      s += `<button class="row ${S.sel === m.id ? 'on' : ''}" data-k="open" data-id="${m.id}"><span class="chipmini" style="--c:${m.color}">${isJump(m) ? `<b>${jumpNo(m)}</b>` : ''}<i class="ti ${act(m.a).icon}"></i>${nameOf(m)}</span><span class="tx"><small>${routeOf(m)}</small></span><i class="ti ti-chevron-right end"></i></button>`;
    }
  }
  return s + '</div>';
}

/* ---------- Toast ---------- */
let toastTimer;
function toast(html, ms = 2200) {
  const t = document.getElementById('toast');
  t.innerHTML = `<div class="toast">${html}</div>`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { t.innerHTML = ''; }, ms);
}

/* ---------- Rendering ---------- */
function renderLayer() {
  let s = '';
  for (const m of S.marks) {
    if (m.page === S.page) s += chipHTML(m);
    if (m.to && m.to.page === S.page && isJump(m)) s += landHTML(m);
  }
  if (S.dot && S.dot.page === S.page) s += `<span class="dot" style="left:${S.dot.x * 100}%;top:${S.dot.y * 100}%"></span>`;
  s += H.layer?.() ?? '';
  document.getElementById('layer').innerHTML = s;
}
function render({ keepUI = false } = {}) {
  const tab = document.getElementById('tablet');
  tab.classList.toggle('editing', S.mode === 'edit');
  tab.classList.toggle('playing', S.mode !== 'edit');
  tab.classList.toggle('portrait', S.portrait);
  document.getElementById('svg').innerHTML = sheetSVG(S.page);
  document.getElementById('pg').textContent = `Page ${S.page + 1} of ${PAGES}`;
  document.getElementById('pgs').textContent = `${S.page + 1} / ${PAGES}`;
  renderLayer();
  document.getElementById('tb-right').innerHTML = H.topRight ? H.topRight() : defaultTopRight();
  document.getElementById('backpill').innerHTML = S.back && S.mode !== 'edit' ? `<button class="pill backpill" data-k="back"><i class="ti ti-arrow-back-up"></i>Back to p.${S.back.page + 1}</button>` : '';
  if (!keepUI) document.getElementById('ui').innerHTML = H.ui?.() ?? '';
  for (const b of document.querySelectorAll('#mockbar [data-mode]')) b.classList.toggle('on', b.dataset.mode === S.mode);
  document.querySelector('#mockbar [data-k="orient"]').textContent = S.portrait ? 'Portrait' : 'Landscape';
  H.after?.();
}
function defaultTopRight() {
  if (S.mode === 'edit') {
    return `<button class="iconb" data-k="undo" title="Undo" ${S.undo.length ? '' : 'style="opacity:.35"'}><i class="ti ti-arrow-back-up"></i></button><button class="pill amber" data-k="done">Done</button>`;
  }
  return `<button class="pill lbl" data-k="edit"><i class="ti ti-hand-finger"></i><span>Buttons</span></button><button class="pill lbl"><i class="ti ti-pencil"></i><span>Annotate</span></button><button class="pill lbl"><i class="ti ti-tools"></i><span>Tools</span></button>`;
}

/* ---------- Events ---------- */
function turn(d) {
  const p = Math.max(0, Math.min(PAGES - 1, S.page + d));
  if (p !== S.page) { S.page = p; render({ keepUI: !!H.keepUIOnTurn }); }
}
function base(k, el) {
  const m = sel();
  switch (k) {
    case 'prev': turn(-1); break;
    case 'next': turn(1); break;
    case 'goto': S.page = +el.dataset.p; render({ keepUI: !!H.keepUIOnTurn }); break;
    case 'undo': undo(); break;
    case 'done': S.mode = 'play'; S.sel = null; S.placing = null; S.dot = null; S.cardPick = false; render(); break;
    case 'edit': S.mode = 'edit'; S.back = null; render(); break;
    case 'back': S.page = S.back.page; S.back = null; render(); break;
    case 'mode': S.mode = el.dataset.mode; S.sel = null; S.placing = null; S.dot = null; S.back = null; render(); break;
    case 'orient': S.portrait = !S.portrait; render(); break;
    case 'reset': location.reload(); break;
    case 'open': {
      const o = byId(el.dataset.id);
      S.sel = o.id; S.page = o.page; S.cardPick = false; S.placing = null; render();
      break;
    }
    case 'change': S.cardPick = !S.cardPick; render(); break;
    case 'repick': if (m) changeAction(m, el.dataset.a); break;
    case 'reland': relandSel(); break;
    case 'color': if (m) { snap(); m.color = COLORS[+el.dataset.i]; render(); } break;
    case 'size': if (m) { snap(); m.size = el.dataset.s; render(); } break;
    case 'del': if (m) del(m); break;
    case 'close': S.sel = null; S.cardPick = false; S.placing = null; S.dot = null; render(); break;
    case 'cancel-place': {
      const p = byId(S.placing?.m);
      S.placing = null;
      if (p && !p.to) undo(); else render();
      break;
    }
    default: break;
  }
}

/* A tap on the page: places a landing if one is wanted, else runs the mark
   (playing) or goes to the concept's hooks (editing). */
function sheetClick(e) {
  if (e.target.closest('[data-k]')) return;
  if (S.held) { S.held = false; return; }
  if (S.dragged) { S.dragged = false; return; }
  const chip = e.target.closest('.chip');
  const land = e.target.closest('.land');
  if (S.placing && !chip) {
    const pt = pointToSheet(e.clientX, e.clientY);
    if (pt) setLanding(pt.page, pt.x, pt.y);
    return;
  }
  if (chip) {
    const m = byId(chip.dataset.id);
    if (S.mode === 'edit' && !H.tapRuns) { H.markTap ? H.markTap(m, e) : (S.sel = m.id, S.cardPick = false, render()); } else run(m);
    return;
  }
  if (land) {
    const m = byId(land.dataset.id);
    if (S.mode === 'edit' || H.tapRuns) { S.sel = m.id; S.cardPick = false; render(); }
    return;
  }
  const pt = pointToSheet(e.clientX, e.clientY);
  if (pt && S.mode === 'edit') H.sheetTap?.(pt, e);
  else if (pt) H.playTap?.(pt, e);
}

/* Drag a chip or a landing to move it (editing, or anywhere with H.dragAlways). */
function wireDrag(sheet) {
  let d = null, holdTimer = null;
  sheet.addEventListener('pointerdown', (e) => {
    const chip = e.target.closest('.chip, .land');
    if (H.hold) {
      clearTimeout(holdTimer);
      holdTimer = setTimeout(() => {
        S.held = true;
        d = null;
        const pt = pointToSheet(e.clientX, e.clientY);
        H.hold(chip ? byId(chip.dataset.id) : null, pt, e);
      }, 480);
    }
    if (!chip || (S.mode !== 'edit' && !H.canDrag?.())) return;
    d = { el: chip, id: +chip.dataset.id, land: chip.classList.contains('land'), x: e.clientX, y: e.clientY, moved: false };
  });
  window.addEventListener('pointermove', (e) => {
    if (holdTimer && d === null && Math.hypot(e.movementX, e.movementY) > 4) clearTimeout(holdTimer);
    if (!d) return;
    if (!d.moved && Math.hypot(e.clientX - d.x, e.clientY - d.y) < 6) return;
    if (!d.moved) { snap(); d.moved = true; clearTimeout(holdTimer); }
    const pt = pointToSheet(e.clientX, e.clientY);
    if (!pt) return;
    d.el.style.left = `${pt.x * 100}%`;
    d.el.style.top = `${pt.y * 100}%`;
    d.pt = pt;
  });
  window.addEventListener('pointerup', () => {
    clearTimeout(holdTimer);
    if (d?.moved && d.pt) {
      const m = byId(d.id);
      if (d.land) m.to = { ...m.to, x: d.pt.x, y: d.pt.y }; else { m.x = d.pt.x; m.y = d.pt.y; }
      S.dragged = true;
      setTimeout(() => { S.dragged = false; }, 0);
      render({ keepUI: true });
    }
    d = null;
  });
  sheet.addEventListener('contextmenu', (e) => {
    if (!H.hold) return;
    e.preventDefault();
    const chip = e.target.closest('.chip, .land');
    H.hold(chip ? byId(chip.dataset.id) : null, pointToSheet(e.clientX, e.clientY), e);
  });
}

/* ---------- Building the page ---------- */
const CONCEPTS = [
  ['1-where-then-what.html', '1 · Where, then what'],
  ['2-hold-the-music.html', '2 · Hold the music'],
  ['3-drag-from-shelf.html', '3 · Drag from a shelf'],
  ['4-say-it.html', '4 · Say what it does'],
  ['5-found-in-music.html', '5 · Found in the music'],
];
function init(opts, hooks) {
  H = hooks;
  S.mode = opts.mode ?? 'edit';
  S.marks = opts.empty ? [] : sampleMarks();
  const here = location.pathname.split('/').pop();
  document.getElementById('intro').innerHTML =
    `<nav><a href="index.html">All five</a>${CONCEPTS.map(([f, t]) => `<a href="${f}" class="${f === here ? 'here' : ''}">${t}</a>`).join('')}</nav>` +
    `<div class="num">${opts.num}</div><h1>${opts.title}</h1><p>${opts.desc}</p>${opts.steps ? `<ol>${opts.steps.map((s) => `<li>${s}</li>`).join('')}</ol>` : ''}`;
  document.getElementById('mockbar').innerHTML =
    (opts.modeless ? '<span>No editing mode: every tap plays.</span>' : '<span>Mode:</span><button data-k="mode" data-mode="edit">Editing</button><button data-k="mode" data-mode="play">Playing</button>') +
    '<span class="sp"></span><span>Keys: <kbd>←</kbd> <kbd>→</kbd> turn, <kbd>Ctrl Z</kbd> undo, <kbd>Esc</kbd></span><button data-k="orient">Landscape</button><button data-k="reset">Reset</button>';
  document.getElementById('tablet').innerHTML = `
    <div class="topbar"><div class="side"><button class="pill"><i class="ti ti-chevron-left"></i></button><span id="tb-left"></span></div>
      <div class="t"><b>Harbor Lights Waltz</b><span id="pg"></span></div><div class="side end" id="tb-right"></div></div>
    <div class="stage" id="stage"><div class="sheet" id="sheet"><svg id="svg" viewBox="0 0 600 848"></svg><div class="layer" id="layer"></div></div></div>
    <div class="pagepill" id="pagepill"><button data-k="prev"><i class="ti ti-chevron-left"></i></button><span id="pgs"></span><button data-k="next"><i class="ti ti-chevron-right"></i></button></div>
    <div id="backpill"></div><div id="ui"></div><div id="toast"></div>`;
  const sheet = document.getElementById('sheet');
  sheet.addEventListener('click', sheetClick);
  wireDrag(sheet);
  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-k]');
    if (!el) return;
    if (H.click?.(el.dataset.k, el, e)) return;
    base(el.dataset.k, el);
  });
  document.addEventListener('input', (e) => {
    const k = e.target.dataset.in;
    if (!k) { H.input?.(e); return; }
    const m = sel();
    if (!m) return;
    m[k] = e.target.value;
    renderLayer();
  });
  document.addEventListener('keydown', (e) => {
    if (H.key?.(e)) return;
    const typing = e.target.matches('input');
    if ((e.ctrlKey || e.metaKey) && e.key === 'z') { e.preventDefault(); undo(); return; }
    if (typing) return;
    if (e.key === 'ArrowRight' || e.key === 'PageDown' || e.key === ' ') { e.preventDefault(); turn(1); }
    if (e.key === 'ArrowLeft' || e.key === 'PageUp') { e.preventDefault(); turn(-1); }
    if (e.key === 'Escape') base(S.placing ? 'cancel-place' : 'close');
  });
  render();
}

/* The bar shown while a jump waits for its landing: says what to tap,
   with a strip of pages to pick the page. */
function landingBarHTML(style = '') {
  const m = byId(S.placing?.m);
  if (!m) return '';
  return `<div class="frosted landbar" style="left:50%;transform:translateX(-50%);bottom:64px;padding:10px 12px;display:flex;gap:14px;align-items:center;border-color:var(--amber-line);${style}">
    <span class="chipmini" style="--c:${m.color};display:inline-flex;align-items:center;gap:4px;height:24px;padding:0 9px 0 5px;border-radius:12px;background:var(--c);color:var(--ink);font:600 12px var(--sans)"><b>${jumpNo(m)}</b><i class="ti ${act(m.a).icon}" style="font-size:14px"></i>${nameOf(m)}</span>
    <div><b style="font-size:14px">Now tap where it lands</b><div class="hint">${act(m.a).hint}. Pick the page here, or turn pages.</div></div>
    ${stripHTML()}<button class="btn" data-k="cancel-place">Cancel</button></div>`;
}

/* Puts popover #id beside sheet point (x, y): to its right if there's
   room, else to its left; kept inside the tablet. */
function anchor(id, x, y) {
  const el = document.getElementById(id);
  if (!el) return;
  const p = sheetToTablet(x, y);
  const w = el.offsetWidth, h = el.offsetHeight;
  let left = p.x + 26;
  if (left + w > p.w - 12) left = p.x - 26 - w;
  if (left < 12) left = Math.max(12, Math.min(p.w - w - 12, p.x - w / 2));
  const top = Math.max(70, Math.min(p.h - h - 12, p.y - 60));
  el.style.left = `${left}px`;
  el.style.top = `${top}px`;
}

/* Where the selected mark shows on this page: the button itself, or its
   landing flag (just after choosing where it lands on another page). */
function selSpot() {
  const m = sel();
  if (!m) return null;
  if (m.page === S.page) return { x: m.x, y: m.y };
  if (m.to && m.to.page === S.page) return { x: m.to.x, y: m.to.y };
  return null;
}
