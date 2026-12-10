/* Shared data and actions for the categories manager mockups (on top of ../custom-categories/mock.js). */
SCORES.forEach((s, i) => (s.id = i));
const byId = (id) => SCORES[id];
const COLORS = ['#7cc4fa', '#fb7185', '#34d399', '#b79cff', '#f5b841', '#fdba74', '#5eead4', '#f0abfc'];

/* A category: name, color, values in order, one value per score or several, and who has what. */
let uidN = 0;
function makeCat(name, color, values, of = {}, one = false) {
  const c = { id: 'c' + uidN++, name, color, values: [...values], one, of: {} };
  for (const [sid, vs] of Object.entries(of)) if (vs.length) c.of[sid] = new Set(vs);
  return c;
}
const AGE = { 0: ['Adults'], 1: ['Teens'], 2: ['Teens'], 3: ['Adults'], 4: ['Adults'], 5: ['Teens'], 6: ['Adults'], 7: ['Kids'], 8: ['Teens'], 9: ['Kids'], 10: ['Adults'], 11: ['Teens'], 12: ['Kids', 'Teens'], 13: ['Teens'] };
const CATEGORIES = [
  makeCat('Instrument', COLORS[0], ['Piano', 'Violin', 'Cello', 'Voice', 'Tuba'], Object.fromEntries(SCORES.map((s) => [s.id, s.f.instrument]))),
  makeCat('Occasion', COLORS[1], ['Wedding', 'Funeral', 'Recital', 'Christmas', 'Encore'], Object.fromEntries(SCORES.map((s) => [s.id, s.f.occasion]))),
  makeCat('Age group', COLORS[2], ['Kids', 'Teens', 'Adults'], AGE),
  makeCat('Level', COLORS[4], ['Beginner', 'Intermediate', 'Advanced'], Object.fromEntries(SCORES.map((s) => [s.id, [s.m <= 2 ? 'Beginner' : s.m <= 4 ? 'Intermediate' : 'Advanced']])), true),
];
const catById = (id) => CATEGORIES.find((c) => c.id === id);
const count = (c, v) => SCORES.filter((s) => c.of[s.id]?.has(v)).length;
const scoresIn = (c) => SCORES.filter((s) => c.of[s.id]?.size).length;
const totalValues = () => CATEGORIES.reduce((n, c) => n + c.values.length, 0);
const tint = (c) => `background:${c.color}26`;
const kindLabel = (c) => c.one ? '<span class="kind"><i class="ti ti-circle-dot"></i>One per score</span>' : '<span class="kind"><i class="ti ti-circles"></i>Several per score</span>';

/* Every change goes through here so the manager and Filters both redraw. */
let onChange = () => {};
function changed() { onChange(); if (window.browser) browser.render(); }
const ops = {
  addCat(name) { const c = makeCat(name, COLORS[CATEGORIES.length % COLORS.length], []); CATEGORIES.push(c); changed(); return c; },
  renameCat(c, n) { c.name = n; changed(); },
  color(c, col) { c.color = col; changed(); },
  one(c, v) { c.one = v; changed(); },
  delCat(c) { CATEGORIES.splice(CATEGORIES.indexOf(c), 1); changed(); undoToast(`Deleted ${esc(c.name)}`); },
  moveCat(c, to) { const i = CATEGORIES.indexOf(c); CATEGORIES.splice(i, 1); CATEGORIES.splice(Math.max(0, Math.min(to, CATEGORIES.length)), 0, c); changed(); },
  addValue(c, v) { if (v && !c.values.includes(v)) c.values.push(v); changed(); },
  renameValue(c, v, n) {
    if (!n || n === v) return;
    if (c.values.includes(n)) return ops.merge(c, v, n);
    c.values[c.values.indexOf(v)] = n;
    for (const set of Object.values(c.of)) if (set.delete(v)) set.add(n);
    changed();
  },
  delValue(c, v) { const n = count(c, v); c.values.splice(c.values.indexOf(v), 1); for (const set of Object.values(c.of)) set.delete(v); changed(); undoToast(`Deleted ${esc(v)}${n ? ` · ${plural(n, 'score')} lost it` : ''}`); },
  merge(c, v, into) { const n = count(c, v); for (const set of Object.values(c.of)) if (set.delete(v)) set.add(into); c.values.splice(c.values.indexOf(v), 1); changed(); undoToast(`Merged ${esc(v)} into ${esc(into)} · ${plural(n, 'score')}`); },
  moveValue(c, v, to, toCat = c) {
    const i = c.values.indexOf(v); c.values.splice(i, 1);
    if (toCat === c && to > i) to -= 1;
    if (toCat !== c) {
      for (const [sid, set] of Object.entries(c.of)) if (set.delete(v)) (toCat.of[sid] || (toCat.of[sid] = new Set())).add(v);
      if (toCat.values.includes(v)) { changed(); return; }
    }
    toCat.values.splice(Math.max(0, Math.min(to, toCat.values.length)), 0, v); changed();
  },
};
function undoToast(html) { toast(document.querySelector('.tablet'), `${html} <b style="color:var(--amber);margin-left:6px">Undo</b>`); }

/* Floats a .menu next to an element inside the tablet. */
function floatMenu(anchor, html, { width = 240, alignRight = false } = {}) {
  document.querySelectorAll('.menu').forEach((m) => m.remove());
  const tab = document.querySelector('.tablet');
  const z = parseFloat(tab.style.zoom) || 1;
  const a = anchor.getBoundingClientRect(), t = tab.getBoundingClientRect();
  const m = document.createElement('div');
  m.className = 'menu'; m.style.minWidth = width + 'px'; m.innerHTML = html;
  tab.appendChild(m);
  const top = (a.bottom - t.top) / z + 4;
  m.style.top = Math.max(12, Math.min(top, tab.offsetHeight - m.offsetHeight - 12)) + 'px';
  const left = alignRight ? (a.right - t.left) / z - m.offsetWidth : (a.left - t.left) / z;
  m.style.left = Math.max(12, Math.min(left, tab.offsetWidth - m.offsetWidth - 12)) + 'px';
  return m;
}
function ask(anchor, title, ph, done, val = '') {
  const m = floatMenu(anchor, `<h4>${esc(title)}</h4><div class="newrow"><input placeholder="${esc(ph)}" value="${esc(val)}"><button class="amber-btn" style="height:34px">OK</button></div>`, { width: 280 });
  const inp = m.querySelector('input'); inp.focus(); inp.select();
  const go = () => { const n = inp.value.trim(); if (!n) return; m.remove(); done(n); };
  m.querySelector('.amber-btn').onclick = go; inp.onkeydown = (e) => { if (e.key === 'Enter') go(); if (e.key === 'Escape') m.remove(); };
}

/* The ⋯ menu of a category. */
function catMenu(anchor, c, { rename = true } = {}) {
  const m = floatMenu(anchor, `${rename ? '<button class="mi" data-a="ren"><i class="ti ti-pencil"></i><span class="w">Rename</span></button>' : ''}
    <h4>Color</h4><div class="swatches">${COLORS.map((col) => `<button data-col="${col}" class="${col === c.color ? 'on' : ''}" style="background:${col}"></button>`).join('')}</div>
    <div class="sep"></div><button class="mi" data-a="one"><span class="check ${c.one ? 'on' : ''}"></span><span class="w">One value per score</span></button>
    <button class="mi" data-a="add"><i class="ti ti-plus"></i><span class="w">Add value</span></button>
    <div class="sep"></div><button class="mi" data-a="del" style="color:var(--rose)"><i class="ti ti-trash" style="color:var(--rose)"></i><span class="w">Delete category</span><span class="count">${scoresIn(c)} scores</span></button>`, { width: 250, alignRight: true });
  m.querySelectorAll('[data-col]').forEach((b) => b.onclick = () => { ops.color(c, b.dataset.col); m.remove(); });
  m.querySelectorAll('[data-a]').forEach((b) => b.onclick = () => {
    const a = b.dataset.a; m.remove();
    if (a === 'ren') ask(anchor, 'Rename category', 'Name', (n) => ops.renameCat(c, n), c.name);
    if (a === 'one') ops.one(c, !c.one);
    if (a === 'add') ask(anchor, `New value in ${c.name}`, 'e.g. Tuba', (n) => ops.addValue(c, n));
    if (a === 'del') ops.delCat(c);
  });
}
/* The menu of one value. */
function valueMenu(anchor, c, v) {
  const others = c.values.filter((x) => x !== v);
  const m = floatMenu(anchor, `<h4>${esc(v)} · ${plural(count(c, v), 'score')}</h4>
    <button class="mi" data-a="ren"><i class="ti ti-pencil"></i><span class="w">Rename</span></button>
    <button class="mi" data-a="show"><i class="ti ti-filter"></i><span class="w">Show these scores</span></button>
    ${others.length ? `<div class="sep"></div><h4>Merge into</h4>${others.map((o) => `<button class="mi" data-merge="${esc(o)}"><i class="ti ti-arrow-merge"></i><span class="w">${esc(o)}</span><span class="count">${count(c, o)}</span></button>`).join('')}` : ''}
    <div class="sep"></div><button class="mi" data-a="del" style="color:var(--rose)"><i class="ti ti-trash" style="color:var(--rose)"></i><span class="w">Delete value</span></button>`, { width: 230 });
  m.querySelectorAll('[data-merge]').forEach((b) => b.onclick = () => { m.remove(); ops.merge(c, v, b.dataset.merge); });
  m.querySelectorAll('[data-a]').forEach((b) => b.onclick = () => {
    const a = b.dataset.a; m.remove();
    if (a === 'ren') ask(anchor, 'Rename value', 'Name', (n) => ops.renameValue(c, v, n), v);
    if (a === 'del') ops.delValue(c, v);
    if (a === 'show') { screen('filters'); browser.set(c.id, [v]); }
  });
}

/* Page chrome. */
function navHTML(here) {
  const pages = [['index.html', 'All layouts'], ['1-cards.html', '1 · Cards'], ['2-list-detail.html', '2 · List and detail'], ['3-accordion.html', '3 · Accordion'], ['4-columns.html', '4 · Columns'], ['5-outline.html', '5 · Outline']];
  return `<nav>${pages.map(([h, t]) => `<a href="${h}" class="${h === here ? 'here' : ''}">${t}</a>`).join('')}</nav>`;
}
function mockbarHTML(tip) {
  return `<div class="mockbar">Mockup: <div class="seg" style="width:250px"><button data-screen="mgr" class="on">Categories</button><button data-screen="filters">Filters</button></div><span class="sep"></span><button data-rotate>Portrait</button> ${tip}</div>`;
}
function tabletHTML() {
  return `<div class="frame"><div class="tablet">
    <div class="topbar"><button class="icon-btn"><i class="ti ti-chevron-left"></i></button>
      <div class="t"><b>Nocturne Op. 9 No. 2</b><span>Page 1 of 4</span></div>
      <button class="icon-btn"><i class="ti ti-books"></i></button><button class="icon-btn"><i class="ti ti-info-circle"></i></button></div>
    <div class="stage"><div class="sheet"></div></div><div class="dim"></div>
    <section class="panel mgr" id="mgr"></section><div id="pop" hidden></div></div></div>`;
}
/* The popup's header, like the tag groups popup today. */
function mgrHead(hint = '') {
  return `<header><div style="flex:1"><h2>Categories</h2><div class="msub">My Library · ${CATEGORIES.length} ${CATEGORIES.length === 1 ? 'category' : 'categories'} · ${plural(totalValues(), 'value')}</div></div><button class="icon-btn" data-screen="filters" title="Close"><i class="ti ti-x"></i></button></header>${hint ? `<div class="hint">${hint}</div>` : ''}`;
}

/* Filters drawer with a section per category, and the link back to the manager. */
function setupFilters() {
  window.browser = new Browser(document.getElementById('pop'), {
    groups: () => [
      { key: 'g', title: 'Genre', values: (s) => [s.g] },
      ...CATEGORIES.map((c) => ({ key: c.id, title: c.name, color: c.color, values: (s) => [...(c.of[s.id] || [])] })),
    ],
    drawer: (b) => b.section(b.groups[0]) + CATEGORIES.map((c) => {
      const n = (v) => count(c, v);
      return `<div class="fs"><div class="lab"><span class="dot" style="background:${c.color}"></span>${esc(c.name)}</div><div class="opts">${c.values.map((v) => `<button class="fc ${b.on(c.id, v) ? 'on' : ''}" data-fk="${c.id}" data-fv="${esc(v)}">${esc(v)} <span class="count">${n(v)}</span></button>`).join('') || '<span class="note" style="padding-top:8px">No values yet.</span>'}</div></div>`;
    }).join('') + `<div class="dsep"></div><button class="dlink" data-screen="mgr"><i class="ti ti-category"></i>Edit categories…</button>`,
    chips: (s) => CATEGORIES.flatMap((c) => [...(c.of[s.id] || [])].map((v) => `<span class="mini"><span class="dot" style="background:${c.color}"></span>${esc(v)}</span>`)).slice(0, 4).join(''),
  });
}
function screen(sc) {
  document.querySelectorAll('.mockbar [data-screen]').forEach((x) => x.classList.toggle('on', x.dataset.screen === sc));
  document.getElementById('mgr').hidden = sc !== 'mgr';
  document.getElementById('pop').hidden = sc !== 'filters';
  document.querySelector('.dim').hidden = false;
  document.querySelectorAll('.menu').forEach((m) => m.remove());
  if (sc === 'filters') browser.setOpen(true); else onChange();
}
document.addEventListener('click', (e) => { const b = e.target.closest('[data-screen]'); if (b) screen(b.dataset.screen); });
