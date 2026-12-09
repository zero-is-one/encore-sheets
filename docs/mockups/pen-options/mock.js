// Shared state, reader shell, rail and option parts for the pen options
// mockups. Each concept page defines PANEL(S) returning the panel's HTML
// and calls start().

const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];

const COLORS = ['#111111', '#9CA3AF', '#DC2626', '#2563EB', '#6D5BD0', '#14B8A6', '#FACC15', '#F472B6'];
const MORE = [
  '#000000', '#374151', '#6B7280', '#D1D5DB', '#7F1D1D', '#B91C1C', '#EF4444', '#FCA5A5',
  '#9A3412', '#EA580C', '#F59E0B', '#FDE047', '#166534', '#16A34A', '#4ADE80', '#A3E635',
  '#1E3A8A', '#1D4ED8', '#38BDF8', '#67E8F9', '#581C87', '#9333EA', '#C084FC', '#DB2777',
];
const SMOOTHING = ['Off', 'Low', 'Medium', 'High'];
const DRAGS = [['freehand', 'Freehand'], ['box', 'Box'], ['straight', 'Line']];

const S = {
  pens: [
    { name: 'Black pen', color: '#111111', width: 2, opacity: 1, end: 'round', dashed: false, drag: 'freehand' },
    { name: 'Red pen', color: '#DC2626', width: 2.5, opacity: 1, end: 'round', dashed: false, drag: 'freehand' },
    { name: 'Highlighter', color: '#FACC15', width: 16, opacity: 0.4, end: 'flat', dashed: false, drag: 'freehand' },
    { name: 'Blue pen', color: '#2563EB', width: 2, opacity: 1, end: 'round', dashed: false, drag: 'freehand' },
  ],
  cur: 1,
  tool: 'pen',
  open: true,
  smoothing: 1,
  pressure: true,
  moreColors: false,
  view: '',
};
const pen = () => S.pens[S.cur];
const sizeRange = (p) => (p.end === 'flat' ? [1, 200] : [1, 100]);
const toSlider = (p) => { const [a, b] = sizeRange(p); return Math.round((1000 * Math.log(p.width / a)) / Math.log(b / a)); };
const fromSlider = (p, v) => { const [a, b] = sizeRange(p); const w = a * Math.pow(b / a, v / 1000); return w < 10 ? Math.round(w * 2) / 2 : Math.round(w); };
const fmtSize = (w) => `${w} pt`;
const fmtOpacity = (o) => `${Math.round(o * 100)}%`;
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

// ---------- Drawings ----------

/** A saved pen side-on, pointing left at the page: a pencil for round
 * ends, a marker for flat. */
function silhouette(p, { lit = false, scale = 1 } = {}) {
  const r = sizeRange(p);
  const weight = Math.max(0, Math.min(1, Math.log(p.width / r[0]) / Math.log(r[1] / r[0])));
  const body = lit ? '#6a6c7a' : '#4a4c56';
  const w = 34 * scale, h = 14 * scale;
  if (p.end === 'flat') {
    const nh = 4 + weight * 5;
    return `<svg width="${w}" height="${h}" viewBox="0 0 34 14"><rect x="0.5" y="${7 - nh / 2}" width="5" height="${nh}" rx="0.6" fill="${p.color}" fill-opacity="${Math.max(p.opacity, 0.55)}"/><path d="M5 4.5 L9 2.5 L9 11.5 L5 9.5Z" fill="#8a8c96"/><rect x="9" y="1.5" width="24" height="11" rx="2.5" fill="${body}"/><rect x="25" y="1.5" width="8" height="11" rx="2.5" fill="${p.color}" fill-opacity="${Math.max(p.opacity, 0.55)}"/></svg>`;
  }
  const lead = 1.2 + weight * 2.4;
  return `<svg width="${w}" height="${h}" viewBox="0 0 34 14"><path d="M1 7 L10 2 L10 12Z" fill="#e3c69c"/><path d="M1 7 L${1 + lead * 1.8} ${7 - lead / 2} L${1 + lead * 1.8} ${7 + lead / 2}Z" fill="${p.color}" fill-opacity="${p.opacity}"/><rect x="10" y="2" width="18" height="10" fill="${body}"/><rect x="10" y="6.4" width="18" height="1.2" fill="rgba(255,255,255,.12)"/><rect x="28" y="2" width="3" height="10" fill="${p.color}" fill-opacity="${p.opacity}"/><rect x="31" y="2" width="2.5" height="10" rx="1" fill="#c9c9cf"/></svg>`;
}

/** A wave in the pen's ink on paper. */
function sample(p, { w = 296, h = 46, cls = 'sample' } = {}) {
  const sw = Math.min(p.width, h * 0.4);
  const cap = p.end === 'flat' ? 'butt' : 'round';
  const dash = p.dashed && p.drag === 'freehand' ? `stroke-dasharray="${Math.max(6, sw * 2.5)} ${Math.max(6, sw * 2.5) * 0.8}"` : '';
  const blend = p.end === 'flat' ? 'style="mix-blend-mode:multiply"' : '';
  return `<svg class="${cls}" data-live="sample" viewBox="0 0 ${w} ${h}" preserveAspectRatio="none"><path d="M${sw / 2 + 8} ${h * 0.68} C ${w * 0.35} ${h * 0.05}, ${w * 0.6} ${h * 0.95}, ${w - sw / 2 - 8} ${h * 0.32}" fill="none" stroke="${p.color}" stroke-opacity="${p.opacity}" stroke-width="${sw}" stroke-linecap="${cap}" ${dash} ${blend}/></svg>`;
}

const GLYPHS = {
  round: '<svg viewBox="0 0 34 18"><path d="M6 9 H28" stroke="currentColor" stroke-width="7" stroke-linecap="round"/></svg>',
  flat: '<svg viewBox="0 0 34 18"><path d="M6 9 H28" stroke="currentColor" stroke-width="7" stroke-linecap="butt"/></svg>',
  freehand: '<svg viewBox="0 0 34 18"><path d="M4 12 C10 2, 16 16, 22 7 S30 8, 31 5" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/></svg>',
  box: '<svg viewBox="0 0 34 18"><rect x="5" y="4" width="24" height="10" rx="1" fill="currentColor" fill-opacity=".35" stroke="currentColor" stroke-width="1.6"/></svg>',
  straight: '<svg viewBox="0 0 34 18"><path d="M4 13 L30 5" stroke="currentColor" stroke-width="3" stroke-linecap="round"/></svg>',
  pen: '<svg viewBox="0 0 34 18"><path d="M4 12 C10 4, 16 14, 30 6" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/></svg>',
  marker: '<svg viewBox="0 0 34 18"><path d="M4 9 H30" stroke="currentColor" stroke-opacity=".55" stroke-width="9"/></svg>',
};

// ---------- Option parts (HTML strings) ----------

const UI = {
  scope: (all) => (all
    ? '<span class="scope"><i class="ti ti-users-group"></i>All pens</span>'
    : '<span class="scope"><i class="ti ti-pencil"></i>This pen</span>'),
  name: () => `<input class="namefld" data-name value="${esc(pen().name)}" aria-label="Pen name">`,
  swatches: ({ more = true, small = false, colors = COLORS } = {}) => `<div class="sw${small ? ' small' : ''}">${colors
    .map((c) => `<button data-color="${c}" class="${c === pen().color ? 'on' : ''}" style="background:${c}" aria-label="${c}"></button>`)
    .join('')}${more ? `<button class="more${S.moreColors ? ' open' : ''}" data-more aria-label="More colors"></button>` : ''}</div>`,
  moreColors: () => `<div class="grid24">${MORE.map((c) => `<button data-color="${c}" class="${c === pen().color ? 'on' : ''}" style="background:${c}"></button>`).join('')}</div><div class="hex">Hex <input data-hex value="${pen().color.slice(1)}" maxlength="6"></div>`,
  size: (label = 'Size') => `<div class="sl"><span>${label}</span><input type="range" min="0" max="1000" value="${toSlider(pen())}" data-range="width"><b data-live="width">${fmtSize(pen().width)}</b></div>`,
  opacity: (label = 'Opacity') => `<div class="sl"><span>${label}</span><input type="range" min="10" max="100" step="5" value="${Math.round(pen().opacity * 100)}" data-range="opacity"><b data-live="opacity">${fmtOpacity(pen().opacity)}</b></div>`,
  kind: (big = false) => `<div class="seg${big ? ' big' : ''}"><button data-end="round" class="${pen().end === 'round' ? 'on' : ''}"><span style="width:26px;display:inline-flex">${GLYPHS.pen}</span>Pen</button><button data-end="flat" class="${pen().end === 'flat' ? 'on' : ''}"><span style="width:26px;display:inline-flex">${GLYPHS.marker}</span>Highlighter</button></div>`,
  ends: () => `<div class="tiles" style="grid-template-columns:1fr 1fr">${['round', 'flat'].map((e) => `<button data-end="${e}" class="${pen().end === e ? 'on' : ''}">${GLYPHS[e]}${e === 'round' ? 'Round' : 'Flat'}</button>`).join('')}</div>`,
  drag: () => `<div class="tiles">${DRAGS.map(([k, l]) => `<button data-drag="${k}" class="${pen().drag === k ? 'on' : ''}">${GLYPHS[k]}${l}</button>`).join('')}</div>`,
  smoothing: () => `<div class="seg">${SMOOTHING.map((l, i) => `<button data-smooth="${i}" class="${S.smoothing === i ? 'on' : ''}">${l}</button>`).join('')}</div>`,
  pressure: () => `<div class="swrow"><div class="t"><div>Pressure</div><small>Press harder for a wider line</small></div><button class="toggle${S.pressure ? ' on' : ''}" data-toggle="pressure" aria-label="Pressure"></button></div>`,
  dashed: () => `<div class="swrow"><div class="t"><div>Dashed</div></div><button class="toggle${pen().dashed ? ' on' : ''}" data-toggle="dashed" aria-label="Dashed"></button></div>`,
  done: () => '<button class="amber-btn" data-act="done">Done</button>',
  del: (label = '') => `<button class="${label ? 'soft-btn danger' : 'icon-btn'}" data-act="delete" title="Delete pen" ${S.pens.length < 2 ? 'disabled style="opacity:.3"' : ''}><i class="ti ti-trash"></i>${label}</button>`,
  dup: (label = '') => `<button class="${label ? 'soft-btn' : 'icon-btn'}" data-act="dup" title="Duplicate pen"><i class="ti ti-copy"></i>${label}</button>`,
  strokeSummary: () => `${SMOOTHING[S.smoothing]} smoothing · Pressure ${S.pressure ? 'on' : 'off'}`,
};

// ---------- Shell ----------

function staves() {
  let s = '<text x="400" y="78" text-anchor="middle" font-family="Fraunces, Georgia, serif" font-size="30" fill="#222">Evening Song</text><text x="740" y="108" text-anchor="end" font-family="Inter" font-size="13" fill="#555">Étude No. 3</text>';
  let seed = 7;
  const rnd = () => ((seed = (seed * 9301 + 49297) % 233280) / 233280);
  for (let k = 0; k < 8; k++) {
    const y0 = 160 + k * 112;
    for (let l = 0; l < 5; l++) s += `<line x1="60" x2="740" y1="${y0 + l * 9}" y2="${y0 + l * 9}" stroke="#333" stroke-width="1"/>`;
    for (const x of [60, 230, 400, 570, 740]) s += `<line x1="${x}" x2="${x}" y1="${y0}" y2="${y0 + 36}" stroke="#333" stroke-width="1.2"/>`;
    for (let n = 0; n < 16; n++) {
      const x = 90 + n * 41 + (n % 4) * 4;
      const y = y0 + Math.round(rnd() * 8) * 4.5;
      s += `<ellipse cx="${x}" cy="${y}" rx="5.2" ry="3.8" transform="rotate(-20 ${x} ${y})" fill="#222"/><line x1="${x + 4.8}" x2="${x + 4.8}" y1="${y}" y2="${y - 28}" stroke="#222" stroke-width="1.2"/>`;
    }
  }
  return s;
}

function shell(hint) {
  document.write(`<div class="mockbar">Device: <button data-size="landscape" class="on">Tablet landscape</button><button data-size="portrait">Tablet portrait</button><button data-size="narrow">Narrow desktop window</button><span style="margin-left:8px">${hint}</span></div>
<div class="frame"><div class="tablet"><div class="winbar"><div class="dots"><i></i><i></i><i></i></div><span>Encore Sheets</span></div>
<div class="reader">
  <div class="rtop"><button class="icon-btn"><i class="ti ti-chevron-left"></i></button><b>Evening Song</b><span>p. 2 of 6</span><div class="sp"></div><span class="chip"><i class="ti ti-pencil"></i>Annotating</span></div>
  <div class="stage"><div class="paper">
    <svg viewBox="0 0 800 1090" preserveAspectRatio="none">${staves()}
      <ellipse cx="315" cy="400" rx="80" ry="30" fill="none" stroke="#DC2626" stroke-width="2.5"/>
      <path d="M70 630 H380" stroke="#FACC15" stroke-opacity=".4" stroke-width="16" style="mix-blend-mode:multiply"/>
      <text x="100" y="230" font-family="Georgia" font-style="italic" font-weight="700" font-size="22" fill="#2563EB">p</text>
    </svg>
    <svg class="inkl" viewBox="0 0 800 1090" preserveAspectRatio="none"></svg>
  </div></div>
  <div class="rail"></div>
  <div class="panel" id="panel"></div>
</div></div></div>`);
}

function renderRail() {
  const tools = [['eraser', 'ti-eraser', 'Eraser'], ['select', 'ti-lasso', 'Select'], ['text', 'ti-typography', 'Text'], ['shapes', 'ti-shape', 'Shapes'], ['stamps', 'ti-music', 'Stamps']];
  $('.rail').innerHTML = `<div class="grip"></div>${S.pens
    .map((p, i) => `<button class="slot${S.tool === 'pen' && i === S.cur ? ' on' : ''}" data-pen="${i}" title="${esc(p.name)}">${silhouette(p, { lit: S.tool === 'pen' && i === S.cur })}</button>`)
    .join('')}<button class="slot" data-act="add" title="New pen"><svg width="34" height="14"><rect x="1" y="1" width="32" height="12" rx="2" fill="none" stroke="rgba(255,255,255,.5)" stroke-dasharray="2 2"/><path d="M14.4 7h5.2M17 4.4v5.2" stroke="#fff" stroke-width="1.4" stroke-linecap="round"/></svg></button><div class="div"></div>${tools
    .map(([k, ic, l]) => `<button class="slot${S.tool === k ? ' on' : ''}" data-tool="${k}" title="${l}"><i class="ti ${ic}"></i></button>`)
    .join('')}<div class="div"></div><button class="slot"><i class="ti ti-arrow-back-up"></i></button><button class="slot"><i class="ti ti-arrow-forward-up"></i></button><button class="slot"><i class="ti ti-dots"></i></button>`;
}

function renderPanel() {
  const el = $('#panel');
  el.className = 'panel';
  el.removeAttribute('style');
  el.hidden = !(S.open && S.tool === 'pen');
  if (el.hidden) return;
  el.innerHTML = PANEL(S, el);
  window.afterRender?.(el);
}

function full() { renderRail(); renderPanel(); }

function live() {
  renderRail();
  const p = pen();
  for (const n of $$('#panel [data-live="sample"]')) {
    const vb = n.viewBox.baseVal;
    n.outerHTML = sample(p, { w: vb.width, h: vb.height, cls: n.getAttribute('class') });
  }
  for (const n of $$('[data-live="width"]')) n.textContent = fmtSize(p.width);
  for (const n of $$('[data-live="opacity"]')) n.textContent = fmtOpacity(p.opacity);
  for (const n of $$('[data-live="sil"]')) n.innerHTML = silhouette(p, { lit: true, scale: +(n.dataset.scale || 1) });
  window.onLive?.();
}

function toast(msg, undo) {
  $('.toast')?.remove();
  const t = document.createElement('div');
  t.className = 'toast';
  t.innerHTML = `${msg}<button>Undo</button>`;
  t.querySelector('button').onclick = () => { undo(); t.remove(); full(); };
  $('.reader').append(t);
  setTimeout(() => t.remove(), 4500);
}

const actions = {
  done: () => { S.open = false; S.moreColors = false; S.view = ''; },
  add: () => { S.pens.push({ ...pen(), name: `Pen ${S.pens.length + 1}` }); S.cur = S.pens.length - 1; S.tool = 'pen'; S.open = true; },
  dup: () => { S.pens.splice(S.cur + 1, 0, { ...pen(), name: `${pen().name} copy` }); S.cur += 1; },
  delete: () => {
    if (S.pens.length < 2) return;
    const at = S.cur, gone = S.pens.splice(at, 1)[0];
    S.cur = Math.min(at, S.pens.length - 1);
    S.open = false;
    toast(`${esc(gone.name)} deleted`, () => { S.pens.splice(at, 0, gone); S.cur = at; });
  },
};

function start() {
  for (const b of $$('.mockbar [data-size]')) b.onclick = () => {
    $$('.mockbar [data-size]').forEach((x) => x.classList.toggle('on', x === b));
    const t = $('.tablet');
    t.classList.toggle('portrait', b.dataset.size === 'portrait');
    t.classList.toggle('narrow', b.dataset.size === 'narrow');
    full();
  };
  const root = $('.tablet');
  root.addEventListener('click', (e) => {
    const d = e.target.closest('button')?.dataset;
    if (!d) return;
    const p = pen();
    if (d.pen != null) {
      const i = +d.pen;
      if (S.tool === 'pen' && i === S.cur) S.open = !S.open;
      else { S.cur = i; S.tool = 'pen'; S.open = false; S.view = ''; }
    } else if (d.tool) { S.tool = d.tool; S.open = false; }
    else if (d.color) { p.color = d.color; }
    else if (d.more != null) { S.moreColors = !S.moreColors; }
    else if (d.end) { p.end = d.end; const [a, b] = sizeRange(p); p.width = Math.min(b, Math.max(a, p.width)); if (d.end === 'flat' && p.width < 8) { p.width = 16; p.opacity = 0.4; } }
    else if (d.drag) { p.drag = d.drag; }
    else if (d.smooth != null) { S.smoothing = +d.smooth; }
    else if (d.toggle === 'pressure') { S.pressure = !S.pressure; }
    else if (d.toggle === 'dashed') { p.dashed = !p.dashed; }
    else if (d.set) { const [k, v] = d.set.split(':'); S[k] = v; }
    else if (d.pick != null) { S.cur = +d.pick; }
    else if (d.act && actions[d.act]) { actions[d.act](); }
    else return;
    full();
  });
  root.addEventListener('input', (e) => {
    const t = e.target, p = pen();
    if (t.dataset.range === 'width') p.width = fromSlider(p, +t.value);
    else if (t.dataset.range === 'opacity') p.opacity = +t.value / 100;
    else if (t.dataset.name != null) { p.name = t.value.trim() || 'Pen'; renderRail(); window.onLive?.(); return; }
    else if (t.dataset.hex != null) { if (!/^[0-9a-f]{6}$/i.test(t.value)) return; p.color = `#${t.value.toUpperCase()}`; }
    else return;
    live();
  });
  // Draw on the page with the pen in hand.
  const ink = $('.inkl');
  ink.addEventListener('pointerdown', (e) => {
    if (S.tool !== 'pen') return;
    S.open = false; renderPanel();
    const p = pen(), box = ink.getBoundingClientRect();
    const pt = (ev) => [((ev.clientX - box.left) / box.width) * 800, ((ev.clientY - box.top) / box.height) * 1090];
    const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    const pts = [pt(e)];
    path.setAttribute('fill', 'none');
    path.setAttribute('stroke', p.color);
    path.setAttribute('stroke-opacity', p.opacity);
    path.setAttribute('stroke-width', p.width);
    path.setAttribute('stroke-linecap', p.end === 'flat' ? 'butt' : 'round');
    path.setAttribute('stroke-linejoin', 'round');
    if (p.dashed && p.drag === 'freehand') path.setAttribute('stroke-dasharray', `${p.width * 2.5} ${p.width * 2}`);
    if (p.end === 'flat') path.classList.add('hl');
    ink.append(path);
    ink.setPointerCapture(e.pointerId);
    const move = (ev) => {
      const q = pt(ev);
      if (p.drag === 'straight') { pts.length = 1; }
      if (p.drag === 'box') {
        const [x0, y0] = pts[0];
        path.setAttribute('d', `M${x0} ${y0}H${q[0]}V${q[1]}H${x0}Z`);
        if (p.end === 'flat') { path.setAttribute('fill', p.color); path.setAttribute('fill-opacity', p.opacity); path.setAttribute('stroke-width', 0); }
        return;
      }
      pts.push(q);
      path.setAttribute('d', `M${pts.map((x) => x.join(' ')).join(' L')}`);
    };
    const up = () => { ink.removeEventListener('pointermove', move); ink.removeEventListener('pointerup', up); };
    ink.addEventListener('pointermove', move);
    ink.addEventListener('pointerup', up);
  });
  full();
}
