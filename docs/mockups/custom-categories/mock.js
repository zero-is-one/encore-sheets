/* Shared data and behavior for the custom categories mockups. */

/* The user's own categories in the sample library. */
const CATS = [
  { id: 'instrument', name: 'Instrument', icon: 'music', color: '#7cc4fa' },
  { id: 'occasion', name: 'Occasion', icon: 'confetti', color: '#fb7185' },
  { id: 'book', name: 'Book', icon: 'book-2', color: '#34d399', one: true },
];
const PALETTE = ['#7cc4fa', '#fb7185', '#34d399', '#b79cff', '#f5b841', '#fdba74', '#5eead4', '#f0abfc'];

/* t title, c composer, g genre, m minutes, tags (plain tags), f: values per category. */
const SCORES = [
  { t: 'Nocturne Op. 9 No. 2', c: 'Chopin', g: 'Romantic', m: 5, tags: ['recital', 'memorized'], f: { instrument: ['Piano'], occasion: ['Recital'], book: ['Chopin Nocturnes'] } },
  { t: 'Gymnopédie No. 1', c: 'Satie', g: 'Impressionist', m: 3, tags: ['memorized'], f: { instrument: ['Piano'], occasion: ['Wedding'], book: ['Satie Piano Works'] } },
  { t: 'Clair de lune', c: 'Debussy', g: 'Impressionist', m: 5, tags: ['to learn'], f: { instrument: ['Piano'], occasion: ['Recital', 'Wedding'], book: ['Suite bergamasque'] } },
  { t: 'Ave Maria', c: 'Schubert', g: 'Romantic', m: 4, tags: [], f: { instrument: ['Voice', 'Piano'], occasion: ['Wedding', 'Funeral'], book: ['Schubert Lieder'] } },
  { t: 'Méditation', c: 'Massenet', g: 'Romantic', m: 5, tags: ['to learn'], f: { instrument: ['Violin'], occasion: ['Wedding'], book: ['Violin Favorites'] } },
  { t: 'The Swan', c: 'Saint-Saëns', g: 'Romantic', m: 3, tags: ['memorized'], f: { instrument: ['Cello'], occasion: ['Recital', 'Funeral'], book: ['Cello Showpieces'] } },
  { t: 'Air on the G String', c: 'Bach', g: 'Baroque', m: 5, tags: [], f: { instrument: ['Violin', 'Cello'], occasion: ['Wedding', 'Funeral'], book: ['Violin Favorites'] } },
  { t: 'Prelude in C', c: 'Bach', g: 'Baroque', m: 2, tags: ['warm-up', 'memorized'], f: { instrument: ['Piano'], occasion: [], book: ['Well-Tempered Clavier'] } },
  { t: 'Maple Leaf Rag', c: 'Joplin', g: 'Ragtime', m: 3, tags: ['encore'], f: { instrument: ['Piano'], occasion: ['Encore'], book: ['Joplin Rags'] } },
  { t: 'Silent Night', c: 'Gruber', g: 'Folk', m: 3, tags: [], f: { instrument: ['Voice'], occasion: ['Christmas'], book: ['Christmas Carols'] } },
  { t: 'O Holy Night', c: 'Adam', g: 'Romantic', m: 4, tags: ['to learn'], f: { instrument: ['Voice', 'Piano'], occasion: ['Christmas'], book: ['Christmas Carols'] } },
  { t: 'Canon in D', c: 'Pachelbel', g: 'Baroque', m: 5, tags: [], f: { instrument: ['Violin', 'Cello'], occasion: ['Wedding'], book: ['Violin Favorites'] } },
  { t: 'Für Elise', c: 'Beethoven', g: 'Classical', m: 3, tags: ['encore', 'memorized'], f: { instrument: ['Piano'], occasion: ['Encore'], book: [] } },
  { t: 'Hallelujah', c: 'Cohen', g: 'Contemporary', m: 4, tags: ['warm-up'], f: { instrument: ['Voice'], occasion: ['Wedding', 'Funeral'], book: [] } },
];

const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const fold = (s) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
const plural = (n, w) => `${n} ${n === 1 ? w : w + 's'}`;

/* How many scores have each value. */
function valueCounts(values) {
  const out = {};
  for (const s of SCORES) for (const v of new Set(values(s))) out[v] = (out[v] || 0) + 1;
  return out;
}

/* The Scores popover with its Filters drawer, driven by a list of filter
   groups: { key, title, values(score) → [], color?, icon? }. Values within a
   group widen the match, groups narrow it, as in the app. */
class Browser {
  constructor(host, o) {
    this.o = o; this.sel = {}; this.open = false;
    host.innerHTML = `
      <section class="panel pop">
        <div class="phead"><h2>Scores</h2><div class="search"><i class="ti ti-search"></i>Search scores</div>
          <span class="slot-head"></span>
          <button class="fbtn" data-f><i class="ti ti-adjustments-horizontal"></i>Filters<b hidden></b></button>
          <button class="icon-btn"><i class="ti ti-x"></i></button></div>
        <div class="slot-bar"></div>
        <div class="pbody"><aside class="side"></aside><div class="rows"></div></div>
        <div class="backdrop" hidden></div>
        <aside class="drawer" hidden>
          <header><h3>Filters</h3><button class="reset">Reset</button><button class="icon-btn" data-close><i class="ti ti-x"></i></button></header>
          <div class="active"></div><div class="dbody"></div>
          <div class="dfoot"><button class="amber-btn" data-close></button></div>
        </aside>
      </section>`;
    this.el = host.firstElementChild;
    this.$ = (q) => this.el.querySelector(q);
    this.$('[data-f]').onclick = () => this.setOpen(!this.open);
    this.$('.backdrop').onclick = () => this.setOpen(false);
    for (const b of this.el.querySelectorAll('[data-close]')) b.onclick = () => this.setOpen(false);
    this.$('.reset').onclick = () => { this.sel = {}; this.render(); };
    this.el.addEventListener('click', (e) => {
      const b = e.target.closest('[data-fk]');
      if (b) this.toggle(b.dataset.fk, b.dataset.fv);
    });
    this.render();
  }
  get groups() { return this.o.groups(); }
  set(key, vals) { this.sel[key] = new Set(vals); this.render(); }
  toggle(key, v) {
    const s = this.sel[key] || (this.sel[key] = new Set());
    s.has(v) ? s.delete(v) : s.add(v);
    this.render();
  }
  on(key, v) { return !!(this.sel[key] && this.sel[key].has(v)); }
  activeCount() { return Object.values(this.sel).filter((s) => s.size).length; }
  matches(s) {
    return this.groups.every((g) => {
      const want = this.sel[g.key];
      return !want || !want.size || g.values(s).some((v) => want.has(v));
    });
  }
  setOpen(v) { this.open = v; this.render(); }
  shown() { return SCORES.filter((s) => this.matches(s)); }
  render() {
    // Drop selections for groups that no longer exist.
    const keys = new Set(this.groups.map((g) => g.key));
    for (const k of Object.keys(this.sel)) if (!keys.has(k)) delete this.sel[k];
    const shown = this.shown();
    const rows = this.$('.rows');
    rows.innerHTML = this.o.rows ? this.o.rows(shown, this) : shown.map((s) => this.row(s)).join('') || '<div class="empty">No scores match these filters.</div>';
    const n = this.activeCount();
    const fb = this.$('[data-f]');
    fb.classList.toggle('on', this.open || n > 0);
    fb.querySelector('b').hidden = !n;
    fb.querySelector('b').textContent = n;
    this.$('.backdrop').hidden = this.$('.drawer').hidden = !this.open;
    this.$('.reset').disabled = !n;
    this.$('.dfoot button').textContent = `Show ${plural(shown.length, 'score')}`;
    this.$('.active').innerHTML = this.groups.filter((g) => this.sel[g.key] && this.sel[g.key].size).map((g) =>
      `<span class="achip">${esc([...this.sel[g.key]].join(', '))}<button data-clear="${g.key}"><i class="ti ti-x"></i></button></span>`).join('');
    for (const b of this.el.querySelectorAll('[data-clear]')) b.onclick = (e) => { e.stopPropagation(); delete this.sel[b.dataset.clear]; this.render(); };
    this.$('.dbody').innerHTML = this.o.drawer ? this.o.drawer(this) : this.groups.map((g) => this.section(g)).join('');
    this.o.after && this.o.after(this, shown);
  }
  /* One drawer section: the group's values as chips with counts. */
  section(g, opts = {}) {
    const counts = valueCounts(g.values);
    const vals = Object.keys(counts).sort((a, b) => a.localeCompare(b));
    if (!vals.length && !opts.keepEmpty) return '';
    const dot = g.color ? `<span class="dot" style="background:${g.color}"></span>` : '';
    return `<div class="fs ${opts.stacked ? 'stacked' : ''}"><div class="lab">${dot}${esc(g.title)}</div><div class="opts">${
      vals.map((v) => `<button class="fc ${this.on(g.key, v) ? 'on' : ''}" data-fk="${g.key}" data-fv="${esc(v)}">${esc(v)} <span class="count">${counts[v]}</span></button>`).join('')
      || '<span class="note" style="padding-top:8px">No scores have one yet.</span>'}</div></div>`;
  }
  row(s, chips) {
    const c = chips !== undefined ? chips : this.o.chips ? this.o.chips(s) : '';
    return `<div class="srow"><div class="thumb"></div><div class="grow"><b>${esc(s.t)}</b><span>${esc(s.c)} · ${esc(s.g)}</span></div><div class="rchips">${c}</div><span class="min">${s.m} min</span></div>`;
  }
}

/* A page of music behind the panels (no real score). */
function sheetSVG() {
  let out = '<svg viewBox="0 0 600 848"><g stroke="#262626" fill="#262626">';
  out += '<text x="300" y="70" font-family="Georgia" font-size="28" text-anchor="middle" stroke="none">Nocturne in E-flat</text>';
  for (let s = 0; s < 9; s++) {
    const y = 120 + s * 80;
    for (let l = 0; l < 5; l++) out += `<line x1="50" x2="550" y1="${y + l * 8}" y2="${y + l * 8}" stroke-width="1"/>`;
    for (let n = 0; n < 12; n++) {
      const x = 90 + n * 38, ny = y + ((n * 7 + s * 3) % 9) * 4;
      out += `<ellipse cx="${x}" cy="${ny}" rx="5" ry="3.6" transform="rotate(-20 ${x} ${ny})"/><line x1="${x + 4.5}" x2="${x + 4.5}" y1="${ny}" y2="${ny - 24}" stroke-width="1.2"/>`;
    }
  }
  return out + '</g></svg>';
}

function toast(root, html) {
  const t = document.createElement('div');
  t.className = 'toast';
  t.innerHTML = html;
  root.appendChild(t);
  setTimeout(() => t.remove(), 2600);
}

/* Closes any open .menu on an outside click. */
document.addEventListener('mousedown', (e) => {
  if (!e.target.closest('.menu') && !e.target.closest('[data-menu]')) document.querySelectorAll('.menu').forEach((m) => m.remove());
});

/* The mock bar's Portrait button turns the tablet. */
document.addEventListener('click', (e) => {
  const b = e.target.closest('[data-rotate]');
  if (!b) return;
  document.querySelector('.tablet').classList.toggle('portrait');
  b.classList.toggle('on');
  fit();
});

/* Shrinks the device to fit narrow browser windows. */
function fit() {
  for (const t of document.querySelectorAll('.tablet')) {
    t.style.zoom = 1;
    t.style.zoom = Math.min(1, (document.documentElement.clientWidth - 48) / (t.offsetWidth + 24));
  }
}
addEventListener('resize', fit);
addEventListener('DOMContentLoaded', () => {
  for (const el of document.querySelectorAll('.sheet')) el.innerHTML = sheetSVG();
  fit();
});
