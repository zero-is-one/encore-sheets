/* Shared bits for the score categories mockups (on top of ../custom-categories/mock.js). */
SCORES.forEach((s, i) => (s.id = i));
const byId = (id) => SCORES[id];

/* A user category: a name, its values, and which scores have which values. */
function makeCat(id, name, color, values, of = {}, one = false) {
  const c = { id, name, color, values: [...values], one, of: {} };
  for (const [sid, vs] of Object.entries(of)) c.of[sid] = new Set(vs);
  return c;
}
const valsOf = (c, s) => [...(c.of[s.id] || [])];
function setVal(c, s, v, on) {
  const set = c.of[s.id] || (c.of[s.id] = new Set());
  if (on === undefined) on = !set.has(v);
  if (on && c.one) set.clear();
  on ? set.add(v) : set.delete(v);
}
const filled = (c) => SCORES.filter((s) => c.of[s.id]?.size).length;

/* Sample values. */
const INSTRUMENT_OF = Object.fromEntries(SCORES.map((s) => [s.id, s.f.instrument]));
const AGE_OF = { 0: ['Adults'], 1: ['Teens'], 2: ['Teens'], 3: ['Adults'], 4: ['Adults'], 5: ['Teens'], 6: ['Adults'], 7: ['Kids'], 8: ['Teens'], 9: ['Kids'], 10: ['Adults'], 11: ['Teens'], 12: ['Kids', 'Teens'], 13: ['Teens'] };
const instrumentCat = () => makeCat('ins', 'Instrument', '#7cc4fa', ['Cello', 'Piano', 'Violin', 'Voice'], INSTRUMENT_OF);
const ageCat = (filledIn = true) => makeCat('age', 'Age group', '#34d399', ['Kids', 'Teens', 'Adults'], filledIn ? AGE_OF : {});

/* Built-in filters the app has today, above the user's own. */
const BUILT_IN = [
  { key: 'g', title: 'Genre', values: (s) => [s.g] },
  { key: 'c', title: 'Composer', values: (s) => [s.c] },
];
const catGroups = (cats) => [...BUILT_IN, ...cats.map((c) => ({ key: c.id, title: c.name, color: c.color, values: (s) => valsOf(c, s) }))];

/* A Filters section for a category, listing every value (even unused ones). */
function catSection(b, c, tools = '') {
  const n = (v) => SCORES.filter((s) => c.of[s.id]?.has(v)).length;
  return `<div class="fs stacked"><div class="lab" style="width:100%"><span class="dot" style="background:${c.color}"></span><span style="flex:1">${esc(c.name)}</span>${tools}</div><div class="opts">${
    c.values.map((v) => `<button class="fc ${b.on(c.id, v) ? 'on' : ''}" data-fk="${c.id}" data-fv="${esc(v)}" ${n(v) ? '' : 'style="opacity:.5"'}>${esc(v)} <span class="count">${n(v)}</span></button>`).join('')
    || '<span class="note">No values yet.</span>'}</div></div>`;
}
const builtInSections = (b) => BUILT_IN.map((g) => b.section(g)).join('');
const yourHead = '<div class="dsep"></div><div class="eyebrow">Your categories</div>';

function tabletHTML(extra = '') {
  return `<div class="frame"><div class="tablet">
    <div class="topbar"><button class="icon-btn"><i class="ti ti-chevron-left"></i></button>
      <div class="t"><b>Nocturne Op. 9 No. 2</b><span>Page 1 of 4</span></div>
      <button class="icon-btn on"><i class="ti ti-books"></i></button><button class="icon-btn"><i class="ti ti-info-circle"></i></button></div>
    <div class="stage"><div class="sheet"></div></div><div class="dim"></div>
    <div id="pop"></div>${extra}</div></div>`;
}
function navHTML(here) {
  const pages = [['index.html', 'All concepts'], ['1-in-filters.html', '1 · Made in Filters'], ['2-table.html', '2 · Table'], ['3-sorter.html', '3 · Sorter'], ['4-select-label.html', '4 · Select and set'], ['5-presets.html', '5 · Presets']];
  return `<nav>${pages.map(([h, t]) => `<a href="${h}" class="${h === here ? 'here' : ''}">${t}</a>`).join('')}</nav>`;
}
function rowHTML(s, { lead = '', chips = '', tail = '', attrs = '' } = {}) {
  return `<div class="srow" data-id="${s.id}" ${attrs}>${lead}<div class="thumb"></div><div class="grow"><b>${esc(s.t)}</b><span>${esc(s.c)} · ${esc(s.g)}</span></div><div class="rchips">${chips}</div>${tail}</div>`;
}
const catChips = (cats, s) => cats.flatMap((c) => valsOf(c, s).map((v) => `<span class="mini"><span class="dot" style="background:${c.color}"></span>${esc(v)}</span>`)).join('');

/* Floats a .menu next to an element inside the tablet. */
function floatMenu(anchor, html, { width = 260, alignRight = true } = {}) {
  document.querySelectorAll('.menu').forEach((m) => m.remove());
  const tab = document.querySelector('.tablet');
  const z = parseFloat(tab.style.zoom) || 1;
  const a = anchor.getBoundingClientRect(), t = tab.getBoundingClientRect();
  const m = document.createElement('div');
  m.className = 'menu';
  m.style.minWidth = width + 'px';
  m.innerHTML = html;
  tab.appendChild(m);
  const top = (a.bottom - t.top) / z + 4;
  m.style.top = Math.max(12, Math.min(top, tab.offsetHeight - m.offsetHeight - 12)) + 'px';
  m.style.left = alignRight ? Math.max(12, (a.right - t.left) / z - m.offsetWidth) + 'px' : Math.min((a.left - t.left) / z, tab.offsetWidth - m.offsetWidth - 12) + 'px';
  return m;
}
function promptMenu(anchor, title, ph, done, val = '') {
  const m = floatMenu(anchor, `<h4>${esc(title)}</h4><div class="newrow"><input placeholder="${esc(ph)}" value="${esc(val)}"><button class="amber-btn" style="height:34px">OK</button></div>`, { width: 280, alignRight: false });
  const inp = m.querySelector('input'); inp.focus(); inp.select();
  const go = () => { const n = inp.value.trim(); if (!n) return; m.remove(); done(n); };
  m.querySelector('.amber-btn').onclick = go; inp.onkeydown = (e) => { if (e.key === 'Enter') go(); };
}
const nextColor = (cats) => PALETTE[(cats.length + 2) % PALETTE.length];
