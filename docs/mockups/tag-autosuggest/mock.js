/* Shared data and behaviour for the tag autosuggest mockups. */

/* What the sample library already uses, with how many scores use each. */
const VOCAB = {
  composers: { Bach: 22, Chopin: 14, Beethoven: 12, Mozart: 11, Debussy: 9, Schubert: 7, Schumann: 6, Brahms: 5,
    Rachmaninoff: 5, Liszt: 4, Ravel: 4, 'Fauré': 3, Satie: 3, Joplin: 3, Grieg: 2, Gershwin: 2, 'Clara Schumann': 2, Scarlatti: 2 },
  genres: { Romantic: 31, Baroque: 24, Classical: 19, Impressionist: 11, Ragtime: 4, Jazz: 4, Film: 3, Contemporary: 3, Folk: 2 },
  tags: { recital: 12, 'to learn': 11, 'sight-reading': 9, memorized: 8, 'warm-up': 7, wedding: 6, 'Sunday service': 6,
    'slow practice': 5, 'exam 2027': 4, encore: 4, 'left hand': 3, 'pedal study': 3, 'student piece': 3, nocturne: 3, waltz: 5 },
  labels: { Henle: 18, Peters: 12, 'Bärenreiter': 9, 'Public domain scan': 15, Schirmer: 6, 'Wiener Urtext': 4, 'My arrangement': 3 },
  setlistLabels: { 'Sunday recital': 3, 'Wedding set': 2, 'Spring concert': 1, 'Exam program': 1, 'Church': 4 },
};

/* Picked most recently on this device, newest first. */
const RECENT = { composers: ['Chopin', 'Satie'], genres: ['Romantic'], tags: ['to learn', 'recital', 'nocturne'], labels: ['Henle'], setlistLabels: ['Sunday recital'] };

/* Lower case without accents, so "faure" finds "Fauré". */
const fold = (s) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();

/* Vocab words matching q, not yet picked: starts-with first, then by use.
   An empty q gives the most used. */
function matches(vocab, q, picked = [], max = 8) {
  const f = fold(q.trim());
  const taken = new Set(picked.map(fold));
  return Object.entries(vocab)
    .filter(([w]) => !taken.has(fold(w)) && fold(w).includes(f))
    .map(([w, n]) => ({ w, n, pre: fold(w).startsWith(f) || fold(w).split(' ').some((p) => p.startsWith(f)) }))
    .sort((a, b) => (b.pre - a.pre) || (b.n - a.n) || a.w.localeCompare(b.w))
    .slice(0, max);
}

/* Edit distance, for "did you mean". */
function dist(a, b) {
  a = fold(a); b = fold(b);
  const d = Array.from({ length: a.length + 1 }, (_, i) => [i]);
  for (let j = 1; j <= b.length; j++) d[0][j] = j;
  for (let i = 1; i <= a.length; i++) for (let j = 1; j <= b.length; j++)
    d[i][j] = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
  return d[a.length][b.length];
}

/* A vocab word q is probably a misspelling or different case of. */
function nearMiss(vocab, q) {
  const t = q.trim();
  if (t.length < 4) return null;
  let best = null;
  for (const w of Object.keys(vocab)) {
    if (w === t) return null;
    const d = fold(w) === fold(t) ? 0.5 : dist(w, t);
    if (d <= 2 && (!best || d < best.d)) best = { w, d };
  }
  return best && best.w;
}

const esc = (s) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

/* w with the part matching q marked. */
function hl(w, q) {
  const i = fold(w).indexOf(fold(q.trim()));
  if (!q.trim() || i < 0) return esc(w);
  const n = q.trim().length;
  return esc(w.slice(0, i)) + '<mark>' + esc(w.slice(i, i + n)) + '</mark>' + esc(w.slice(i + n));
}

/* A chip field. opts: vocab, values, accent, single, placeholder,
   onInput(field) after any typing or change, onKey(field, e) → true when handled. */
class TagField {
  constructor(el, opts) {
    this.el = el; this.o = opts; this.values = [...(opts.values || [])]; this.armed = false;
    el.classList.add('tf');
    this.render();
  }
  get q() { return this.input.value.split(',').pop(); }
  render(fresh) {
    const keep = this.input && document.activeElement === this.input;
    const txt = this.input ? this.input.value : '';
    this.el.innerHTML = this.values.map((v, i) =>
      `<span class="tchip ${this.o.accent ? 'accent' : ''} ${fresh === v ? 'new' : ''} ${this.armed && i === this.values.length - 1 ? 'armed' : ''}">${esc(v)}<button class="x" data-i="${i}"><i class="ti ti-x"></i></button></span>`
    ).join('') + `<label class="tin"><span class="ghost"></span><input placeholder="${esc(this.o.placeholder || 'Add')}" spellcheck="false"></label>`;
    this.input = this.el.querySelector('input');
    this.ghost = this.el.querySelector('.ghost');
    this.input.value = txt;
    for (const b of this.el.querySelectorAll('.x')) b.onclick = () => this.remove(this.values[+b.dataset.i]);
    this.input.oninput = () => {
      this.armed = false;
      if (this.input.value.includes(',')) {
        const parts = this.input.value.split(','), rest = parts.pop();
        this.input.value = '';
        parts.forEach((p) => this.add(p));
        this.input.value = rest;
      }
      this.changed();
    };
    this.input.onkeydown = (e) => this.key(e);
    this.input.onfocus = () => this.changed();
    if (keep) this.input.focus();
    this.changed();
  }
  changed() { this.o.onInput && this.o.onInput(this); }
  setGhost(full) {
    const q = this.q;
    if (full && q && fold(full).startsWith(fold(q))) this.ghost.innerHTML = `<i>${esc(q)}</i>${esc(full.slice(q.length))}`;
    else this.ghost.innerHTML = '';
  }
  add(v, { keepText } = {}) {
    v = v.trim();
    if (!v) return;
    if (!this.values.some((x) => fold(x) === fold(v))) {
      if (this.o.single) this.values = [v]; else this.values.push(v);
    }
    if (!keepText) this.input.value = '';
    this.armed = false;
    this.render(v);
    this.input.focus();
    this.o.onAdd && this.o.onAdd(this, v);
  }
  remove(v) { this.values = this.values.filter((x) => x !== v); this.armed = false; this.render(); }
  key(e) {
    if (this.o.onKey && this.o.onKey(this, e)) { e.preventDefault(); return; }
    if (e.key === 'Enter') { e.preventDefault(); this.add(this.q); }
    else if (e.key === 'Backspace' && !this.input.value && this.values.length) {
      e.preventDefault();
      if (this.armed) this.remove(this.values[this.values.length - 1]);
      else { this.armed = true; this.render(); }
    }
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

/* Library cards behind batch edit. */
function libCards(selected = []) {
  const names = ['Nocturne Op. 9', 'Gymnopédie 1', 'Clair de lune', 'Prelude in C', 'Maple Leaf Rag', 'Für Elise', 'Arabesque 1',
    'Waltz in A minor', 'Träumerei', 'Rêverie', 'Invention 4', 'Sonata K. 545', 'Liebestraum', 'Vocalise', 'Pavane'];
  return names.map((n, i) => `<div class="card ${selected.includes(i) ? 'sel' : ''}"><b>${n}</b></div>`).join('');
}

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
