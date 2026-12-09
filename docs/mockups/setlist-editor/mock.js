/* Shared data and behaviour for the setlist editor mockups. */

/* ---------- Sample library ---------- */
const SCORES = [
  [1, 'Nocturne in E-flat major', 'Chopin', ['nocturne', 'recital', 'memorized'], 4],
  [2, 'Gymnopédie No. 1', 'Satie', ['wedding', 'slow practice'], 3],
  [3, 'Clair de lune', 'Debussy', ['recital', 'wedding'], 6],
  [4, 'Prelude in C major', 'Bach', ['warm-up', 'Sunday service'], 2],
  [5, 'Maple Leaf Rag', 'Joplin', ['encore', 'to learn'], 4],
  [6, 'Für Elise', 'Beethoven', ['student piece'], 3],
  [7, 'Arabesque No. 1', 'Debussy', ['recital'], 5],
  [8, 'Waltz in A minor', 'Chopin', ['waltz', 'student piece'], 2],
  [9, 'Träumerei', 'Schumann', ['encore', 'slow practice'], 2],
  [10, 'Rêverie', 'Debussy', ['to learn'], 4],
  [11, 'Invention No. 4', 'Bach', ['warm-up', 'sight-reading'], 2],
  [12, 'Sonata K. 545', 'Mozart', ['exam 2027'], 9],
  [13, 'Liebestraum No. 3', 'Liszt', ['recital', 'to learn'], 7],
  [14, 'Vocalise', 'Rachmaninoff', ['wedding'], 4],
  [15, 'Pavane', 'Fauré', ['wedding', 'Sunday service'], 5],
  [16, 'Canon in D', 'Pachelbel', ['wedding', 'Sunday service'], 3],
  [17, 'Jesu, Joy of Man’s Desiring', 'Bach', ['wedding', 'Sunday service'], 4],
  [18, 'Ave Maria', 'Schubert', ['wedding', 'Sunday service'], 3],
  [19, 'Air on the G String', 'Bach', ['wedding'], 3],
  [20, 'The Entertainer', 'Joplin', ['encore'], 4],
  [21, 'Prelude in E minor', 'Chopin', ['slow practice', 'memorized'], 2],
  [22, 'Moonlight Sonata, I', 'Beethoven', ['recital', 'memorized'], 6],
  [23, 'Rhapsody in Blue (arr.)', 'Gershwin', ['to learn'], 12],
  [24, 'Morning Mood', 'Grieg', ['student piece'], 3],
  [25, 'Hallelujah Chorus (arr.)', 'Handel', ['Sunday service'], 6],
  [26, 'Amazing Grace (arr.)', 'Traditional', ['Sunday service'], 2],
  [27, 'Nocturne in C-sharp minor', 'Chopin', ['nocturne', 'to learn'], 4],
  [28, 'Sicilienne', 'Fauré', ['recital'], 4],
  [29, 'Wedding March', 'Mendelssohn', ['wedding'], 5],
  [30, 'Bridal Chorus', 'Wagner', ['wedding'], 3],
  [31, 'Minuet in G', 'Bach', ['student piece', 'warm-up'], 1],
  [32, 'Gnossienne No. 1', 'Satie', ['slow practice'], 3],
  [33, 'Salut d’Amour', 'Elgar', ['wedding', 'encore'], 3],
  [34, 'Spring (The Four Seasons)', 'Vivaldi', ['wedding'], 5],
  [35, 'Ballade No. 1', 'Chopin', ['exam 2027', 'to learn'], 12],
  [36, 'Of Foreign Lands and Peoples', 'Schumann', ['student piece'], 1],
].map(([id, title, composer, tags, pages]) => ({ id, title, composer, tags, pages }));

/* Most recently played first. */
const RECENT = [17, 16, 3, 1, 2, 9, 22, 5, 18, 29];

/* Tag groups (the new colored categories). */
const GROUPS = [
  { name: 'Occasion', color: 'var(--violet)', tags: ['wedding', 'Sunday service', 'recital', 'encore'] },
  { name: 'Status', color: 'var(--emerald)', tags: ['to learn', 'memorized', 'exam 2027'] },
  { name: 'Practice', color: 'var(--sky)', tags: ['warm-up', 'slow practice', 'sight-reading', 'student piece'] },
  { name: 'Form', color: 'var(--rose)', tags: ['nocturne', 'waltz'] },
];
const tagColor = (t) => (GROUPS.find((g) => g.tags.includes(t)) || {}).color;

/* Other setlists in the library, with their folders. */
const SETLISTS = [
  { name: 'Easter Sunday', folder: 'Church', ids: [4, 17, 25, 18, 26] },
  { name: 'Advent II', folder: 'Church', ids: [4, 15, 18, 26] },
  { name: 'Harvest festival', folder: 'Church', ids: [17, 26, 25] },
  { name: 'Morgan & Lee wedding', folder: 'Weddings', ids: [16, 19, 29, 30, 33] },
  { name: 'June garden wedding', folder: 'Weddings', ids: [2, 14, 3, 34] },
  { name: 'Spring recital', folder: 'Recitals 2027', ids: [1, 3, 7, 13, 22] },
  { name: 'Exam program', folder: 'Recitals 2027', ids: [12, 35, 11] },
  { name: 'Jazz brunch', folder: 'Gigs', ids: [5, 20, 23] },
  { name: 'Hotel lobby Fridays', folder: 'Gigs', ids: [2, 32, 3, 9, 10] },
  { name: 'Student showcase', folder: 'Students', ids: [6, 8, 24, 31, 36] },
  { name: 'Lessons: Mia', folder: 'Students', ids: [6, 31] },
  { name: 'Practice warm-ups', folder: '', ids: [11, 31, 4] },
];

/* Folders already used, most used first. */
const FOLDERS = Object.entries(SETLISTS.reduce((m, l) => (l.folder && (m[l.folder] = (m[l.folder] || 0) + 1), m), {}))
  .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]));
const LABELS = ['Wedding', 'Sunday service', 'Recital', 'Gig', 'Lesson'];

/* The setlist being edited in every mockup. */
const START = { name: 'Ellis & Park wedding', label: 'Wedding', folder: '', notes: 'Ceremony 2pm, Rose Hall. Bring the stand light.',
  entries: [16, 29, { ph: 'Hymn TBC' }, 2, 17] };

const byId = (id) => SCORES.find((s) => s.id === id);
const secs = (s) => Math.round((s.pages * 0.9 + 0.6) * 60);
const fmt = (t) => `${(t / 60) | 0}:${String(t % 60).padStart(2, '0')}`;
const fold = (s) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const $ = (sel, el = document) => el.querySelector(sel);
const $$ = (sel, el = document) => [...el.querySelectorAll(sel)];

/* w with the part matching q marked. */
function hl(w, q) {
  q = (q || '').trim();
  const i = fold(w).indexOf(fold(q));
  if (!q || i < 0) return esc(w);
  return esc(w.slice(0, i)) + '<mark>' + esc(w.slice(i, i + q.length)) + '</mark>' + esc(w.slice(i + q.length));
}

/* A tiny cover: a pale page with a colored title bar. */
const cover = (s) => `<span class="cv" style="--h:${(s.id * 47) % 360}"></span>`;
const tagDots = (s, max = 2) => s.tags.slice(0, max).map((t) => `<span class="tagdot" style="--c:${tagColor(t) || 'var(--w30)'}">${esc(t)}</span>`).join('');

/* Scores matching q by title, composer or tag: title starts first. */
function search(q, pool = SCORES) {
  const f = fold(q.trim());
  if (!f) return pool;
  return pool
    .map((s) => {
      const t = fold(s.title), c = fold(s.composer);
      const rank = t.startsWith(f) ? 0 : t.split(/\W+/).some((p) => p.startsWith(f)) ? 1 : c.startsWith(f) ? 2 : t.includes(f) ? 3 : c.includes(f) ? 4 : s.tags.some((x) => fold(x).includes(f)) ? 5 : 9;
      return { s, rank };
    })
    .filter((x) => x.rank < 9)
    .sort((a, b) => a.rank - b.rank || a.s.title.localeCompare(b.s.title))
    .map((x) => x.s);
}

/* ---------- Running order ---------- */
/* Rows with grips (pointer drag reorders), select (Alt+↑/↓ moves,
   Delete removes), ✕, placeholders and "Add placeholder". */
class Order {
  constructor(el, opts = {}) {
    this.el = el; this.o = opts; this.k = 0; this.sel = null; this.fresh = null;
    this.entries = START.entries.map((e) => (typeof e === 'number' ? { k: this.k++, id: e } : { k: this.k++, ph: e.ph }));
    this.listeners = [];
    el.classList.add('olist');
    this.render();
    document.addEventListener('keydown', (e) => this.key(e));
  }
  on(fn) { this.listeners.push(fn); }
  changed() { this.render(); this.listeners.forEach((f) => f(this)); }
  has(id) { return this.entries.some((e) => e.id === id); }
  pos(id) { return this.entries.findIndex((e) => e.id === id) + 1; }
  get pieces() { return this.entries.filter((e) => e.id).length; }
  get seconds() { return this.entries.reduce((t, e) => t + (e.id ? secs(byId(e.id)) : 0), 0); }
  statsHTML() { return `<b>${this.pieces}</b> pieces · <b>${Math.round(this.seconds / 60)}</b> min`; }
  add(id, index = this.entries.length) {
    const e = { k: this.k++, id };
    this.entries.splice(index, 0, e);
    this.fresh = e.k;
    this.changed();
    const row = this.el.querySelector(`[data-k="${e.k}"]`);
    row && row.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
  }
  addPlaceholder(note = '') { const e = { k: this.k++, ph: note }; this.entries.push(e); this.fresh = e.k; this.changed(); }
  remove(k) {
    const i = this.entries.findIndex((e) => e.k === k);
    const [gone] = this.entries.splice(i, 1);
    if (this.sel === k) this.sel = null;
    this.changed();
    toast(`Removed ${gone.id ? byId(gone.id).title : 'placeholder'}`, () => { this.entries.splice(i, 0, gone); this.changed(); });
  }
  removeScore(id) { const e = this.entries.find((x) => x.id === id); e && this.remove(e.k); }
  fill(k, id) { this.entries.find((e) => e.k === k).id = id; delete this.entries.find((e) => e.k === k).ph; this.fresh = k; this.changed(); }
  sort(how) {
    const sc = this.entries.filter((e) => e.id), ph = this.entries.filter((e) => !e.id);
    if (how === 'title') sc.sort((a, b) => byId(a.id).title.localeCompare(byId(b.id).title));
    if (how === 'recent') sc.sort((a, b) => (RECENT.indexOf(b.id) + 99) % 99 - (RECENT.indexOf(a.id) + 99) % 99);
    if (how === 'random') sc.sort(() => Math.random() - 0.5);
    if (how !== 'manual') { this.entries = [...sc, ...ph]; this.changed(); }
  }
  rowHTML(e, i) {
    const s = e.id && byId(e.id);
    const cls = ['orow', s ? '' : 'ph', this.sel === e.k ? 'sel' : '', this.fresh === e.k ? 'fresh' : ''].join(' ');
    const tx = s ? `<b>${esc(s.title)}</b><span>${esc(s.composer)}</span>`
      : `<b>${esc(e.ph || 'Placeholder')}</b><span>Placeholder · tap to choose a score</span>`;
    return `<div class="${cls}" data-k="${e.k}"><span class="n">${i + 1}</span><span class="grip"><i class="ti ti-grip-vertical"></i></span>
      <div class="tx">${tx}</div>${s ? `<span class="tm">${fmt(secs(s))}</span>` : ''}<button class="x" title="Remove"><i class="ti ti-x"></i></button></div>`;
  }
  render() {
    this.el.innerHTML = this.entries.map((e, i) => this.rowHTML(e, i)).join('')
      + (this.entries.length ? '' : `<div class="empty">${this.o.emptyText || 'Add scores from the library.'}</div>`)
      + (this.o.footer || '') + `<button class="addph"><i class="ti ti-plus"></i>Add placeholder</button>`;
    this.fresh = null;
    for (const row of $$('.orow', this.el)) {
      const k = +row.dataset.k;
      $('.x', row).onclick = (ev) => { ev.stopPropagation(); this.remove(k); };
      $('.grip', row).onpointerdown = (ev) => this.drag(ev, row);
      row.onclick = () => {
        this.sel = this.sel === k ? null : k; this.changed();
        const e = this.entries.find((x) => x.k === k);
        if (!e.id && this.o.onPlaceholder) this.o.onPlaceholder(e, row);
      };
    }
    $('.addph', this.el).onclick = () => this.addPlaceholder();
    this.o.onRender && this.o.onRender(this);
  }
  /* Reorder by dragging a grip. */
  drag(ev, row) {
    ev.preventDefault();
    row.classList.add('lift');
    const y0 = ev.clientY, rows = $$('.orow', this.el), h = row.offsetHeight + 6, from = rows.indexOf(row);
    let to = from;
    const move = (e) => {
      const dy = e.clientY - y0;
      row.style.transform = `translateY(${dy}px)`;
      to = Math.max(0, Math.min(rows.length - 1, from + Math.round(dy / h)));
      rows.forEach((r, i) => { if (r !== row) r.style.transform = i > from && i <= to ? `translateY(${-h}px)` : i < from && i >= to ? `translateY(${h}px)` : ''; });
    };
    const up = () => {
      removeEventListener('pointermove', move); removeEventListener('pointerup', up);
      const [e] = this.entries.splice(from, 1); this.entries.splice(to, 0, e);
      if (from !== to) this.o.onManual && this.o.onManual();
      this.changed();
    };
    addEventListener('pointermove', move); addEventListener('pointerup', up);
  }
  key(e) {
    if (this.sel == null || /INPUT|TEXTAREA/.test(document.activeElement.tagName) || document.activeElement.isContentEditable) return;
    const i = this.entries.findIndex((x) => x.k === this.sel);
    if (e.altKey && (e.key === 'ArrowUp' || e.key === 'ArrowDown')) {
      const to = i + (e.key === 'ArrowUp' ? -1 : 1);
      if (to < 0 || to >= this.entries.length) return;
      this.entries.splice(to, 0, this.entries.splice(i, 1)[0]); this.changed(); e.preventDefault();
    } else if (e.key === 'Delete' || e.key === 'Backspace') { this.remove(this.sel); e.preventDefault(); }
    else if (e.key === 'Escape') { this.sel = null; this.render(); }
  }
  /* Index to insert at for a pointer at clientY (for drags from the library). */
  dropIndex(y) {
    const rows = $$('.orow', this.el);
    for (let i = 0; i < rows.length; i++) { const r = rows[i].getBoundingClientRect(); if (y < r.top + r.height / 2) return i; }
    return rows.length;
  }
}

/* Lets el be dragged into order (a score row or cover). Tap still works. */
function dragToOrder(el, id, order) {
  el.addEventListener('pointerdown', (ev) => {
    if (ev.target.closest('button') || ev.button !== 0) return;
    const x0 = ev.clientX, y0 = ev.clientY;
    let ghost = null, line = null;
    const move = (e) => {
      if (!ghost && Math.hypot(e.clientX - x0, e.clientY - y0) < 8) return;
      if (!ghost) {
        ghost = document.createElement('div'); ghost.className = 'ghostrow';
        ghost.innerHTML = cover(byId(id)) + esc(byId(id).title); document.body.append(ghost);
        line = document.createElement('div'); line.className = 'dropline';
      }
      ghost.style.left = e.clientX + 'px'; ghost.style.top = e.clientY + 'px';
      const r = order.el.getBoundingClientRect();
      line.remove();
      if (e.clientX > r.left && e.clientX < r.right && e.clientY > r.top && e.clientY < r.bottom) {
        const i = order.dropIndex(e.clientY), rows = $$('.orow', order.el);
        (rows[i] ? rows[i].before(line) : (rows.length ? rows[rows.length - 1].after(line) : order.el.prepend(line)));
      }
    };
    const up = (e) => {
      removeEventListener('pointermove', move); removeEventListener('pointerup', up);
      if (!ghost) return;
      ghost.remove(); line.remove();
      const r = order.el.getBoundingClientRect();
      if (e.clientX > r.left && e.clientX < r.right && e.clientY > r.top && e.clientY < r.bottom) order.add(id, order.dropIndex(e.clientY));
    };
    addEventListener('pointermove', move); addEventListener('pointerup', up);
  });
}

/* ---------- Folder suggestions ---------- */
/* Existing folders matching q (most used first) and whether q is new. */
function folderMatches(q) {
  const f = fold(q.trim());
  const list = FOLDERS.filter(([n]) => fold(n).includes(f))
    .sort((a, b) => (fold(b[0]).startsWith(f) - fold(a[0]).startsWith(f)) || b[1] - a[1]);
  return { list, isNew: !!f && !FOLDERS.some(([n]) => fold(n) === f) };
}

/* A text field with a dropdown of existing folders. opts: value, onPick,
   ghost (inline completion). */
class FolderCombo {
  constructor(el, opts = {}) {
    this.el = el; this.o = opts; this.value = opts.value || ''; this.hi = 0;
    el.classList.add('fld');
    el.innerHTML = `<i class="ti ti-folder"></i><span class="ghost"></span><input placeholder="${opts.placeholder || 'Folder'}" spellcheck="false"><div class="dd" hidden></div>`;
    this.input = $('input', el); this.dd = $('.dd', el); this.ghost = $('.ghost', el);
    this.input.value = this.value;
    this.input.onfocus = () => { this.input.select(); this.open(); };
    this.input.oninput = () => { this.hi = 0; this.open(); };
    this.input.onblur = () => setTimeout(() => this.close(), 120);
    this.input.onkeydown = (e) => this.key(e);
  }
  items() {
    const q = this.input.value === this.value ? '' : this.input.value;
    const { list, isNew } = folderMatches(q);
    const out = list.map(([n, c]) => ({ n, c, q }));
    if (isNew) out.push({ n: q.trim(), create: true });
    if (this.value && !q) out.push({ none: true });
    return out;
  }
  open() {
    const items = this.items(); this.cur = items;
    const q = this.input.value === this.value ? '' : this.input.value;
    this.dd.hidden = false;
    this.dd.innerHTML = `<h4>${q ? 'Folders' : 'Your folders'}</h4>` + items.map((it, i) =>
      it.create ? `<button class="it create ${i === this.hi ? 'on' : ''}" data-i="${i}"><i class="ti ti-folder-plus"></i><span class="w">New folder “${esc(it.n)}”</span></button>`
      : it.none ? `<button class="it ${i === this.hi ? 'on' : ''}" data-i="${i}"><i class="ti ti-folder-off"></i><span class="w" style="color:var(--w60)">No folder</span></button>`
      : `<button class="it ${i === this.hi ? 'on' : ''} ${it.n === this.value ? 'cur' : ''}" data-i="${i}"><i class="ti ti-folder"></i><span class="w">${hl(it.n, it.q)}</span><span class="count">${it.c} setlist${it.c > 1 ? 's' : ''}</span>${it.n === this.value ? '<i class="ti ti-check" style="color:var(--amber)"></i>' : ''}</button>`
    ).join('') + `<div class="foot"><span><kbd>↑</kbd> <kbd>↓</kbd> choose</span><span><kbd>Enter</kbd> pick</span><span><kbd>Esc</kbd> close</span></div>`;
    for (const b of $$('.it', this.dd)) b.onmousedown = (e) => { e.preventDefault(); this.pick(items[+b.dataset.i]); };
    const top = items[this.hi];
    if (this.o.ghost && q && top && !top.create && !top.none && fold(top.n).startsWith(fold(q)))
      this.ghost.innerHTML = `<i>${esc(q)}</i>${esc(top.n.slice(q.length))}`;
    else this.ghost.innerHTML = '';
  }
  close() { this.dd.hidden = true; this.ghost.innerHTML = ''; this.input.value = this.value; }
  pick(it) {
    this.value = it.none ? '' : it.n; this.input.value = this.value; this.close(); this.input.blur();
    this.o.onPick && this.o.onPick(this.value, it.create);
    if (it.create) toast(`New folder “${it.n}”`);
  }
  key(e) {
    const n = this.cur ? this.cur.length : 0;
    if (e.key === 'ArrowDown') { this.hi = (this.hi + 1) % n; this.open(); e.preventDefault(); }
    else if (e.key === 'ArrowUp') { this.hi = (this.hi + n - 1) % n; this.open(); e.preventDefault(); }
    else if (e.key === 'Enter' || (e.key === 'Tab' && this.ghost.textContent)) { this.cur[this.hi] && this.pick(this.cur[this.hi]); e.preventDefault(); }
    else if (e.key === 'Escape') { this.close(); this.input.blur(); }
  }
}

/* ---------- Bits every concept uses ---------- */
const ORDERS = [['manual', 'Manual', 'hand-click'], ['title', 'Title', 'sort-ascending-letters'], ['recent', 'Least recently played', 'clock'], ['random', 'Random', 'arrows-shuffle']];
/* Play order chips in el; picking one sorts order. */
function playOrder(el, order, compact) {
  let cur = 'manual';
  const draw = () => {
    el.innerHTML = (compact ? '' : '<span class="lbl" style="margin-right:4px">Play order</span>') + ORDERS.map(([k, l, i]) =>
      `<button class="pchip ${k === cur ? 'on' : ''}" data-k="${k}"><i class="ti ti-${i}"></i>${l}</button>`).join('');
    for (const b of $$('button', el)) b.onclick = () => { cur = b.dataset.k; order.sort(cur); draw(); };
  };
  el.classList.add('porder');
  order.o.onManual = () => { cur = 'manual'; draw(); };
  draw();
}

/* The top bar: back, name (click to edit), extra, Share, Play, Done.
   Every way out saves; Done says so. */
function topbar(el, extra = '') {
  el.className = 'etop';
  el.innerHTML = `<button class="round plain" title="Back"><i class="ti ti-arrow-left"></i></button>
    <div class="name"><b spellcheck="false">${esc(START.name)}</b><i class="ti ti-pencil"></i></div>${extra}
    <button class="round" title="Share"><i class="ti ti-share"></i></button>
    <button class="round" title="Play"><i class="ti ti-player-play-filled"></i></button>
    <button class="amber-btn done"><i class="ti ti-check"></i>Done</button>`;
  $('[title=Play]', el).onclick = () => toast('Saved. Opening the first piece in the reader');
  $('.done', el).onclick = () => toast('Saved. Back to where you came from');
  const b = $('.name b', el);
  $('.name', el).onclick = () => { b.contentEditable = true; b.focus(); document.getSelection().selectAllChildren(b); };
  b.onblur = () => { b.contentEditable = false; };
  b.onkeydown = (e) => { if (e.key === 'Enter') { e.preventDefault(); b.blur(); } };
}

let toastTimer;
function toast(msg, undo) {
  const host = $('.tablet');
  $$('.toast', host).forEach((t) => t.remove());
  const t = document.createElement('div'); t.className = 'toast';
  t.innerHTML = `<span>${esc(msg)}</span>${undo ? '<button>Undo</button>' : ''}`;
  if (undo) $('button', t).onclick = () => { undo(); t.remove(); };
  host.append(t);
  clearTimeout(toastTimer); toastTimer = setTimeout(() => t.remove(), 3500);
}

/* ---------- Device size buttons and fitting ---------- */
const sizeListeners = [];
const onSize = (fn) => sizeListeners.push(fn);
document.addEventListener('click', (e) => {
  const b = e.target.closest('[data-size]');
  if (!b) return;
  const t = $('.tablet');
  t.classList.remove('portrait', 'narrow');
  if (b.dataset.size !== 'landscape') t.classList.add(b.dataset.size);
  $$('[data-size]').forEach((x) => x.classList.toggle('on', x === b));
  sizeListeners.forEach((f) => f(b.dataset.size));
  fit();
});
const sizeIs = (s) => s === 'landscape' ? !$('.tablet').classList.contains('portrait') && !$('.tablet').classList.contains('narrow') : $('.tablet').classList.contains(s);

/* Shrinks the device to fit narrow browser windows. */
function fit() {
  for (const t of $$('.tablet')) {
    t.style.zoom = 1;
    t.style.zoom = Math.min(1, (document.documentElement.clientWidth - 48) / (t.offsetWidth + 24));
  }
}
addEventListener('resize', fit);
addEventListener('DOMContentLoaded', fit);

/* Mock bar markup: size buttons and a hint. */
function mockbar(hint) {
  document.write(`<div class="mockbar">Device: <button data-size="landscape" class="on">Tablet landscape</button><button data-size="portrait">Tablet portrait</button><button data-size="narrow">Narrow desktop window</button><span style="margin-left:8px">${hint}</span></div>`);
}
