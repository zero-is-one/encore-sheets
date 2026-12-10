// Shared data, the score card and the reader frame for the title dropdown
// mockups. Each concept page sets window.renderPop(S) (HTML of the dropdown)
// and optionally window.popClass(S); everything clickable carries data-act.

const SCORES = {
  1: { title: 'Minuet in G Major', composer: 'J. S. Bach', cat: 'BWV Anh. 114', era: 'Baroque', pages: 4, min: 2, tags: ['Recital', 'Grade 3'] },
  2: { title: 'Prelude in C Major', composer: 'J. S. Bach', cat: 'BWV 846', era: 'Baroque', pages: 2, min: 3, tags: ['Recital'] },
  3: { title: 'Gymnopédie No. 1', composer: 'Erik Satie', cat: '', era: 'Impressionist', pages: 3, min: 4, tags: ['Recital', 'Slow'] },
  4: { title: 'Für Elise', composer: 'Ludwig van Beethoven', cat: 'WoO 59', era: 'Classical', pages: 5, min: 3, tags: ['Encore'] },
  5: { title: 'Clair de Lune', composer: 'Claude Debussy', cat: 'L. 75/3', era: 'Impressionist', pages: 7, min: 5, tags: ['Recital', 'Grade 7'] },
  6: { title: 'Nocturne in E-flat Major', composer: 'Frédéric Chopin', cat: 'Op. 9 No. 2', era: 'Romantic', pages: 4, min: 4, tags: ['Recital'] },
  7: { title: 'The Entertainer', composer: 'Scott Joplin', cat: '', era: 'Ragtime', pages: 4, min: 4, tags: ['Encore', 'Fun'] },
  8: { title: 'Arabesque No. 1', composer: 'Claude Debussy', cat: 'L. 66', era: 'Impressionist', pages: 6, min: 4, tags: [] },
};
const SETLISTS = [
  { id: 'spring', name: 'Spring Recital', ids: [2, 1, 3, 6, 5, 8, 4, 7] },
  { id: 'sunday', name: 'Sunday Service', ids: [3, 6, 2] },
  { id: 'encores', name: 'Encores', ids: [4, 7, 5] },
];
const SET = SETLISTS[0];

const S = {
  inSet: true, // reading from SET, or the score on its own
  slot: 2, // open piece's slot in SET
  solo: 5, // score open outside a setlist
  device: 'land', // land | portrait | narrow
  members: false, // the card's "In N setlists" expanded
  peek: null, // concept 5: slot whose card is peeked
  tab: 'setlist', // concept 2
  orderOpen: false, // concept 4
};

const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);
const openId = () => (S.inSet ? SET.ids[S.slot] : S.solo);
const byline = (s) => [s.composer, s.cat].filter(Boolean).join(' · ');

/** THE score card. Same markup whatever the state: the only input is the score. */
function scoreCard(id) {
  const s = SCORES[id];
  const tags = [s.era, ...s.tags];
  const lists = SETLISTS.filter((l) => l.ids.includes(id));
  const names = lists.map((l) => l.name).join(', ');
  return `<div class="card">
    <div class="ch">
      <div class="ct"><h2>${esc(s.title)}</h2><div class="cc">${esc(byline(s))}</div><div class="cp">${s.pages} pages · ${s.min} min</div></div>
      <button class="pen" data-act="edit" title="Edit details"><i class="ti ti-pencil"></i></button>
    </div>
    <div class="chips">${tags.map((t) => `<span class="chip">${esc(t)}</span>`).join('')}</div>
    <button class="memb ${S.members ? 'open' : ''}" data-act="members">
      <i class="ti ti-playlist"></i>${lists.length ? `In ${lists.length} setlist${lists.length > 1 ? 's' : ''}` : 'In no setlists'}
      <span class="names">${esc(names)}</span><i class="ti ti-chevron-down chev"></i>
    </button>
    ${S.members ? `<div class="mlist">
      ${lists.map((l) => `<button class="mlink" data-act="read-in" data-id="${l.id}"><i class="ti ti-playlist"></i><span class="nm">${esc(l.name)}</span>
        ${S.inSet && l === SET ? '<span class="rd">READING</span>' : `<span class="pos">${l.ids.indexOf(id) + 1} of ${l.ids.length}</span><i class="ti ti-chevron-right" style="color:var(--w45);font-size:11px"></i>`}</button>`).join('')}
      <button class="dashed" data-act="toast" data-msg="Add to setlist… opens the checklist"><i class="ti ti-plus"></i>Add to setlist…</button>
    </div>` : ''}
  </div>`;
}

/* ---------- Setlist building blocks the concepts share ---------- */
function setHead({ count = true, tools = true } = {}) {
  const mins = SET.ids.reduce((a, i) => a + SCORES[i].min, 0);
  return `<div class="shead"><div class="sn"><b>${esc(SET.name)}</b>${count ? `<span>${S.slot + 1} of ${SET.ids.length} · ${SET.ids.length} pieces · ${mins} min</span>` : ''}</div>
    ${tools ? `<button class="ib" data-act="toast" data-msg="Search the running order"><i class="ti ti-search"></i></button>
    <button class="ib amber" data-act="toast" data-msg="Opens the setlist editor" title="Edit setlist"><i class="ti ti-pencil"></i></button>` : ''}</div>`;
}
function progress() {
  return `<div class="progress">${SET.ids.map((_, i) => `<i class="${i < S.slot ? 'done' : i === S.slot ? 'here' : ''}"></i>`).join('')}</div>`;
}
function pieceRow(i, extra = '') {
  const s = SCORES[SET.ids[i]];
  const here = i === S.slot;
  return `<button class="prow ${here ? 'here' : i < S.slot ? 'played' : ''}" data-act="go" data-slot="${i}">
    <span class="n">${i + 1}</span><span class="tx"><b>${esc(s.title)}</b><span>${esc(s.composer)}</span></span>
    ${here ? '<span class="open-pill">OPEN</span>' : `<span class="tm">${s.min}:00</span>`}${extra}</button>`;
}
function orderRows() {
  return `<div class="order">${SET.ids.map((_, i) => pieceRow(i)).join('')}</div>`;
}
function stepBar() {
  const last = S.slot >= SET.ids.length - 1;
  const next = last ? '' : SCORES[SET.ids[S.slot + 1]].title;
  return `<div class="stepbar">
    <button class="step" data-act="prev" ${S.slot === 0 ? 'disabled' : ''}><i class="ti ti-chevron-left"></i>Previous</button>
    <button class="step next" data-act="next" ${last ? 'disabled' : ''}><span>${last ? 'End of setlist' : 'Next: ' + esc(next)}</span><i class="ti ti-chevron-right"></i></button>
  </div>`;
}

/* ---------- Frame ---------- */
function topbar() {
  const s = SCORES[openId()];
  const title = S.inSet
    ? `<span class="eb">${esc(SET.name.toUpperCase())} · ${S.slot + 1} OF ${SET.ids.length}</span><b>${esc(s.title)}</b>`
    : `<b>${esc(s.title)}</b><small>${esc(s.composer)} · ${s.pages} pages</small>`;
  return `<div class="topbar">
    <button class="tb"><i class="ti ti-arrow-left"></i></button><button class="tb hide-n"><i class="ti ti-books"></i></button>
    <span class="sp"></span>
    <button class="titleblock ${S.popOpen ? 'open' : ''}" data-act="toggle">${title}</button>
    <button class="tb hide-n"><i class="ti ti-bookmark"></i></button><button class="tb hide-n"><i class="ti ti-pencil"></i></button><button class="tb"><i class="ti ti-dots"></i></button>
  </div>`;
}
function render() {
  const t = document.getElementById('tablet');
  t.className = 'tablet ' + (S.device === 'land' ? '' : S.device);
  const s = SCORES[openId()];
  const cls = window.popClass ? window.popClass(S) : '';
  t.innerHTML = `${topbar()}
    <div class="sheetpage"><h6>${esc(s.title)}</h6>${'<div class="st"></div>'.repeat(9)}</div>
    ${S.popOpen ? `<div class="scrim" data-act="toggle"></div><section class="pop ${cls}">${window.renderPop(S)}</section>` : ''}
    <div class="toast" id="toast" hidden></div>`;
  document.querySelectorAll('.mockbar [data-mode]').forEach((b) => b.classList.toggle('on', (b.dataset.mode === 'in') === S.inSet));
  document.querySelectorAll('.mockbar [data-device]').forEach((b) => b.classList.toggle('on', b.dataset.device === S.device));
  window.afterRender?.();
}
let toastTimer;
function toast(msg) {
  const el = document.getElementById('toast');
  el.textContent = msg; el.hidden = false;
  clearTimeout(toastTimer); toastTimer = setTimeout(() => (el.hidden = true), 1800);
}
function goSlot(i) {
  S.slot = Math.max(0, Math.min(SET.ids.length - 1, i));
  S.peek = null;
}

document.addEventListener('click', (e) => {
  const b = e.target.closest('[data-act],[data-mode],[data-device]');
  if (!b || b.disabled) return;
  if (b.dataset.mode) { S.inSet = b.dataset.mode === 'in'; S.peek = null; S.popOpen = true; return render(); }
  if (b.dataset.device) { S.device = b.dataset.device; return render(); }
  const a = b.dataset.act;
  const fn = window.acts?.[a];
  if (fn) { fn(b); return render(); }
  switch (a) {
    case 'toggle': S.popOpen = !S.popOpen; break;
    case 'members': S.members = !S.members; break;
    case 'edit': return toast('Opens the score details');
    case 'toast': return toast(b.dataset.msg);
    case 'read-in': {
      const l = SETLISTS.find((x) => x.id === b.dataset.id);
      if (l !== SET) return toast(`Reads it from ${l.name}`);
      S.inSet = true; S.slot = SET.ids.indexOf(openId()); break;
    }
    case 'go': goSlot(+b.dataset.slot); break;
    case 'prev': goSlot(S.slot - 1); break;
    case 'next': goSlot(S.slot + 1); break;
    default: return;
  }
  render();
});
document.addEventListener('keydown', (e) => {
  if (!S.inSet) return;
  if (e.key === 'ArrowRight' || e.key === 'PageDown') { goSlot(S.slot + 1); render(); }
  if (e.key === 'ArrowLeft' || e.key === 'PageUp') { goSlot(S.slot - 1); render(); }
});
S.popOpen = true;
window.addEventListener('DOMContentLoaded', render);

/** The page chrome shared by every concept. */
function chrome({ n, title, intro }) {
  const pages = [
    ['1-card-on-top.html', '1 · Card on top'],
    ['2-tabs.html', '2 · Score | Setlist tabs'],
    ['3-side-by-side.html', '3 · Side by side'],
    ['4-up-next.html', '4 · Card + up next'],
    ['5-card-in-order.html', '5 · Card in the order'],
  ];
  document.write(`<div class="intro"><nav><a href="index.html">All concepts</a>${pages.map(([h, t], i) => `<a href="${h}" class="${i + 1 === n ? 'here' : ''}">${t}</a>`).join('')}</nav>
    <div class="num">CONCEPT ${n}</div><h1>${title}</h1><p>${intro}</p></div>
    <div class="mockbar">Reading: <button data-mode="in">From “Spring Recital”</button><button data-mode="out">Score on its own</button>
    <span class="sep"></span><button data-device="land">Tablet landscape</button><button data-device="portrait">Tablet portrait</button><button data-device="narrow">Narrow window</button>
    <span class="sep"></span>← → step through the setlist</div>
    <div class="frame"><div class="tablet" id="tablet"></div></div>`);
}
