/* The songbook index list shared by the concept 2 variations (2a–2e).
   Each page builds its own header and calls sbInit() with its elements;
   only the top of the popover differs between them. */

const SB = { sort: 'az', recent: [], recentInList: false };
const SORTS = { az: ['sort-a-z', 'Title'], page: ['sort-ascending-numbers', 'Page'], recent: ['history', 'Recent'] };
const letterOf = (b) => fold(b.title.replace(/^(the|a|an)\s+/i, ''))[0].toUpperCase();

function sbSeedRecent() {
  SB.recent.length = 0;
  const seed = S.book.marks.length > 20 ? ['Shenandoah', 'Danny Boy', 'Red River Valley', 'Simple Gifts'] : ['III. Rondo', 'Cadenza'];
  for (const t of seed) { const b = S.book.marks.find((m) => m.title === t); if (b) SB.recent.push(b); }
}

function sbRow(b, query) {
  const here = hereMarks()[0] === b;
  return `<div class="res ${here ? 'here' : ''}" data-i="${S.book.marks.indexOf(b)}">
    <span class="bar" style="background:${colorOf(b)};height:22px"></span>
    <div class="grow"><b>${hl(b.title, query)}${here ? ' <span class="here-tag">· YOU\'RE HERE</span>' : ''}</b><small>${hl(b.by ?? (b.piece ? 'Separate piece' : ''), query)}</small></div>
    <span class="num">${b.start}${b.end ? `<span style="color:var(--w25)">–${b.end}</span>` : ''}</span>
    <button class="more"><i class="ti ti-dots"></i></button></div>`;
}

/* The list's rows for the query and sort; the matches count. */
function sbListHTML(query) {
  query = query.trim();
  let found = search(query);
  if (SB.sort === 'az' && !query) found.sort((a, b) => letterOf(a).localeCompare(letterOf(b)) || a.title.localeCompare(b.title));
  if (SB.sort === 'page' && !query) found.sort((a, b) => a.start - b.start);
  if (SB.sort === 'recent' && !query) found = SB.recent.slice();
  if (SB.sort === 'by' && !query) found.sort((a, b) => (a.by ?? '~').localeCompare(b.by ?? '~') || a.title.localeCompare(b.title));
  const pq = pageQuery(query);
  let html = pq ? `<div class="res" data-page="${pq}"><span class="bar" style="background:var(--w25);height:22px"></span><div class="grow"><b>Go to page ${pq}</b><small>${hereMarks(pq)[0]?.title ?? ''}</small></div><span class="num">${pq}</span><span style="width:32px"></span></div>` : '';
  if (SB.recentInList && !query && SB.sort !== 'recent' && SB.recent.length) {
    html += `<div class="letter sub">Recently opened</div>` + SB.recent.slice(0, 3).map((b) => sbRow(b, '')).join('');
  }
  let prev = null;
  for (const b of found) {
    if (SB.sort === 'az' && !query) {
      const L = letterOf(b);
      if (L !== prev) { html += `<div class="letter" id="L-${L}">${L}</div>`; prev = L; }
    }
    html += sbRow(b, query);
  }
  if (!found.length && !pq) html += `<div class="empty">${SB.sort === 'recent' && !query ? 'Pieces you open show here.' : `Nothing called “${hl(query, '')}” in ${S.book.title}.`}</div>`;
  return { html, count: found.length };
}

function sbRailHTML() {
  const letters = new Set(S.book.marks.map(letterOf));
  return 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('').map((L) => `<button ${letters.has(L) ? '' : 'disabled'} data-l="${L}">${L}</button>`).join('');
}

function sbCountText(query, count) {
  const pieces = S.book.marks.filter((b) => b.piece).length;
  return query.trim() ? `${count} of ${S.book.marks.length}` : `${pieces} pieces · ${S.book.marks.length - pieces} bookmarks`;
}

function sbOpen(b) {
  const i = SB.recent.indexOf(b);
  if (i >= 0) SB.recent.splice(i, 1);
  SB.recent.unshift(b);
  goTo(b.start, b.title);
}

/* Wires the list: { pop, list, rail, q, render }. render() redraws the page's
   own parts and calls sbRender() for the list. */
function sbInit({ pop, list, rail, q, render }) {
  pop.addEventListener('click', (e) => {
    const l = e.target.closest('[data-l]');
    if (l) return document.getElementById(`L-${l.dataset.l}`)?.scrollIntoView({ block: 'start', behavior: 'smooth' });
    const r = e.target.closest('[data-page]');
    if (r) return goTo(+r.dataset.page);
    if (e.target.closest('.res .more')) return toast('Edits this bookmark (same editor as today)');
    const x = e.target.closest('[data-i]');
    if (x) sbOpen(S.book.marks[x.dataset.i]);
    const s = e.target.closest('[data-sort]');
    if (s) { SB.sort = s.dataset.sort; render(); list.scrollTop = 0; }
  });
  rail?.addEventListener('pointermove', (e) => { if (e.buttons) e.target.closest('[data-l]:not(:disabled)')?.click(); });
  q.addEventListener('input', render);
  q.addEventListener('keydown', (e) => { if (e.key === 'Escape') { q.value = ''; render(); } });
  listKeys(q, list);
  document.addEventListener('keydown', (e) => { if (e.key === '/' && document.activeElement !== q) { e.preventDefault(); q.focus(); } });
  document.addEventListener('click', (e) => {
    for (const m of document.querySelectorAll('.menu')) if (!e.target.closest('.menu') && !e.target.closest('[data-menu]')) m.hidden = true;
    const mb = e.target.closest('[data-menu]');
    if (mb) { const m = document.getElementById(mb.dataset.menu); m.hidden = !m.hidden; }
  });
  document.addEventListener('ready', () => { document.querySelector('[data-book="songbook"]').click(); document.getElementById('bmBtn').classList.add('on'); });
  document.addEventListener('book', () => { sbSeedRecent(); q.value = ''; render(); });
  document.addEventListener('page', render);
}

/* Fills list and rail; returns the match count. */
function sbRender({ list, rail, q }) {
  const { html, count } = sbListHTML(q.value);
  list.innerHTML = html;
  if (rail) {
    rail.hidden = !!q.value.trim() || SB.sort !== 'az';
    rail.innerHTML = sbRailHTML();
  }
  return count;
}

/* Sizes the ruler beside the popover to the space above the first row. */
function sbRuler(pop, list) {
  let r = pop.querySelector('.ruler');
  if (!r) { r = document.createElement('div'); r.className = 'ruler'; pop.append(r); }
  const top = list.offsetTop;
  r.style.top = '0px';
  r.style.height = `${Math.max(top, 2)}px`;
  r.textContent = `${top}px`;
}

/* The Import and Bookmark this page actions every variation keeps. */
function sbAdd() {
  S.book.marks.push({ title: `Page ${S.page}`, start: S.page, color: 0 });
  toast(`Bookmarked page ${S.page}`);
  document.dispatchEvent(new Event('page'));
}
