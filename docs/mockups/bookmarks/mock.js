/* Shared data and behaviour for the Bookmarks dropdown mockups. */

const COLORS = ['#f5b841', '#38bdf8', '#34d399', '#fb7185', '#a78bfa'];
const COLOR_NAMES = ['Amber', 'Sky', 'Emerald', 'Rose', 'Violet'];

/* Two books: a sonata with a few marks, and a songbook whose index came
   in from CSV (every song is a separate piece). Pages are 1-based here. */
function sonata() {
  return {
    title: 'Sonata in C', pages: 24,
    marks: [
      { title: 'I. Allegro: exposition', start: 1, end: 4, color: 0 },
      { title: 'Development', start: 5, end: 8, color: 0 },
      { title: 'Tricky run, bars 88–96', start: 7, color: 3 },
      { title: 'Recapitulation', start: 9, end: 12, color: 0 },
      { title: 'II. Andante', start: 13, end: 17, color: 4, piece: true },
      { title: 'III. Rondo', start: 18, end: 24, color: 4, piece: true },
      { title: 'Cadenza', start: 22, color: 3 },
    ],
  };
}
const SONGS = [
  ['Amazing Grace', 'Trad.'], ['Arkansas Traveler', 'Trad.'], ['Auld Lang Syne', 'Trad.'], ['Aura Lee', 'G. Poulton'],
  ['Barbara Allen', 'Trad.'], ['Beautiful Dreamer', 'S. Foster'], ['Black Is the Color', 'Trad.'], ['Blow the Man Down', 'Trad.'],
  ['Buffalo Gals', 'Trad.'], ['Camptown Races', 'S. Foster'], ['Careless Love', 'Trad.'], ['Cindy', 'Trad.'],
  ['Clementine', 'Trad.'], ['Cotton-Eyed Joe', 'Trad.'], ['Danny Boy', 'Trad.'], ['Down by the Riverside', 'Trad.'],
  ['Down in the Valley', 'Trad.'], ['Drunken Sailor', 'Trad.'], ['Frankie and Johnny', 'Trad.'], ['Git Along, Little Dogies', 'Trad.'],
  ['Go Tell It on the Mountain', 'Trad.'], ['Goodnight, Ladies', 'Trad.'], ['Greensleeves', 'Trad.'], ['Home on the Range', 'D. Kelley'],
  ['House of the Rising Sun', 'Trad.'], ["I've Been Working on the Railroad", 'Trad.'], ['Jeanie with the Light Brown Hair', 'S. Foster'], ['John Henry', 'Trad.'],
  ['Juanita', 'C. Norton'], ['Little Brown Jug', 'J. Winner'], ['Loch Lomond', 'Trad.'], ['Michael, Row the Boat Ashore', 'Trad.'],
  ['Midnight Special', 'Trad.'], ['Molly Malone', 'J. Yorkston'], ['My Bonnie', 'Trad.'], ['Oh! Susanna', 'S. Foster'],
  ['Old Folks at Home', 'S. Foster'], ['Old Joe Clark', 'Trad.'], ['On Top of Old Smoky', 'Trad.'], ['Polly Wolly Doodle', 'Trad.'],
  ['Red River Valley', 'Trad.'], ['Scarborough Fair', 'Trad.'], ['Shenandoah', 'Trad.'], ["She'll Be Coming Round the Mountain", 'Trad.'],
  ['Simple Gifts', 'J. Brackett'], ['Skip to My Lou', 'Trad.'], ["Soldier's Joy", 'Trad.'], ['Sweet Betsy from Pike', 'Trad.'],
  ['Swing Low, Sweet Chariot', 'W. Willis'], ['The Water Is Wide', 'Trad.'], ['Turkey in the Straw', 'Trad.'], ['Wabash Cannonball', 'Trad.'],
  ['Wayfaring Stranger', 'Trad.'], ['When the Saints Go Marching In', 'Trad.'], ['Whiskey in the Jar', 'Trad.'], ['Yankee Doodle', 'Trad.'],
];
function songbook() {
  const marks = [];
  let p = 3;
  SONGS.forEach(([title, by], i) => {
    const len = 1 + ((i * 7) % 3);
    marks.push({ title, by, start: p, end: len > 1 ? p + len - 1 : undefined, color: [0, 1, 2, 3, 4][(i * 3) % 5], piece: true });
    p += len;
  });
  return { title: 'Campfire Songbook', pages: p + 1, marks };
}

/* The mockup's live state: which book, which page, the jump history. */
const S = { book: sonata(), page: 7, back: [] };
const last = (b) => b.end ?? b.start;
const pagesOf = (b) => (b.end && b.end !== b.start ? `pp. ${b.start}–${b.end}` : `p. ${b.start}`);
const colorOf = (b) => COLORS[b.color];

/* The bookmarks the open page is in, narrowest first. */
function hereMarks(page = S.page) {
  return S.book.marks.filter((b) => page >= b.start && page <= last(b)).sort((a, b) => (last(a) - a.start) - (last(b) - b.start));
}

/* Case- and accent-blind match on title and composer; every word must hit. */
const fold = (s) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
function matches(b, q) {
  const words = fold(q).split(/\s+/).filter(Boolean);
  const hay = fold(`${b.title} ${b.by ?? ''}`);
  return words.every((w) => hay.includes(w));
}
function search(q) {
  q = q.trim();
  if (!q) return S.book.marks.slice();
  const t = fold(q);
  return S.book.marks.filter((b) => matches(b, q)).sort((a, b) => {
    const as = fold(a.title).startsWith(t) ? 0 : 1, bs = fold(b.title).startsWith(t) ? 0 : 1;
    return as - bs || a.start - b.start;
  });
}
/* "45", "p45" or "page 45" as a page number in the book, else null. */
function pageQuery(q) {
  const m = q.trim().match(/^(?:p\.?|page)?\s*(\d{1,4})$/i);
  if (!m) return null;
  const n = +m[1];
  return n >= 1 && n <= S.book.pages ? n : null;
}
/* text with the query's words wrapped in <mark>. */
function hl(text, q) {
  const esc = (s) => s.replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]));
  const words = (q || '').trim().split(/\s+/).filter(Boolean).map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'));
  if (!words.length) return esc(text);
  return esc(text).replace(new RegExp(`(${words.join('|')})`, 'gi'), '<mark>$1</mark>');
}

/* Jumps to page p, remembers where it came from, and says so. */
function goTo(p, label) {
  if (p !== S.page) S.back.push(S.page);
  S.page = p;
  renderPage();
  const back = S.back.length ? `<button class="link" style="color:var(--amber);font-size:13px" onclick="goBack()">Back to p. ${S.back.at(-1)}</button>` : '';
  toast(`<i class="ti ti-bookmark" style="font-size:16px;color:var(--amber)"></i>${label ? `${label} · ` : ''}Page ${p}${back}`);
  document.dispatchEvent(new Event('page'));
}
function goBack() {
  const p = S.back.pop();
  if (p == null) return;
  S.page = p;
  renderPage();
  toast(`<i class="ti ti-arrow-back-up" style="font-size:16px"></i>Back to page ${p}`);
  document.dispatchEvent(new Event('page'));
}
function toast(html, ms = 2600) {
  const el = document.getElementById('toast');
  el.innerHTML = html;
  el.hidden = false;
  el.classList.remove('pop'); void el.offsetWidth; el.classList.add('pop');
  clearTimeout(el._t);
  el._t = setTimeout(() => { el.hidden = true; }, ms);
}

/* The reader's top bar, with the Bookmarks pill lit while open. */
function topbarHTML() {
  const p = (icon, name, id) => `<button class="pill" ${id ? `id="${id}"` : ''}><i class="ti ti-${icon}"></i><span>${name}</span></button>`;
  return `<div class="side">${p('file-music', 'Scores')}${p('playlist', 'Setlists')}${p('search', 'Search')}${p('music-plus', 'Import')}</div>
    <div class="t"><b id="bookTitle"></b><span id="pg"></span></div>
    <div class="side end">${p('brush', 'Annotate')}${p('bookmark', 'Bookmarks', 'bmBtn')}${p('metronome', 'Practice')}${p('tool', 'More')}</div>`;
}
function renderPage() {
  const here = hereMarks()[0];
  document.getElementById('bookTitle').textContent = S.book.title;
  document.getElementById('pg').textContent = `Page ${S.page} of ${S.book.pages}`;
  document.getElementById('pagepill').innerHTML = here
    ? `<i style="background:${colorOf(here)}"></i>${here.title} · ${S.page} / ${S.book.pages}`
    : `${S.page} / ${S.book.pages}`;
}

/* A page of music: staves with a few note heads (no real score). */
function sheetSVG() {
  let out = '<svg viewBox="0 0 600 848"><g stroke="#262626" fill="#262626">';
  for (let s = 0; s < 9; s++) {
    const y = 120 + s * 80;
    for (let l = 0; l < 5; l++) out += `<line x1="50" x2="550" y1="${y + l * 8}" y2="${y + l * 8}" stroke-width="1"/>`;
    for (let n = 0; n < 12; n++) {
      const x = 90 + n * 38, ny = y + ((n * 7 + s * 3) % 9) * 4;
      out += `<ellipse cx="${x}" cy="${ny}" rx="5" ry="3.6" transform="rotate(-20 ${x} ${ny})"/><line x1="${x + 4.5}" x2="${x + 4.5}" y1="${ny}" y2="${ny - 24}" stroke-width="1.2"/>`;
    }
    for (const bx of [210, 360, 550]) out += `<line x1="${bx}" x2="${bx}" y1="${y}" y2="${y + 32}" stroke-width="1.2"/>`;
  }
  return out + '<text x="300" y="70" font-family="Georgia" font-size="26" text-anchor="middle" stroke="none" id="sheetTitle"></text></g></svg>';
}
function renderSheet() {
  const t = document.getElementById('sheetTitle');
  if (t) t.textContent = hereMarks()[0]?.title ?? S.book.title;
}
document.addEventListener('page', renderSheet);

/* Arrow keys move the highlight over the .res rows in list; Enter opens it. */
function listKeys(input, list, onEnter) {
  input.addEventListener('keydown', (e) => {
    const rows = [...list.querySelectorAll('.res')];
    let i = rows.findIndex((r) => r.classList.contains('sel'));
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      e.preventDefault();
      i = Math.max(0, Math.min(rows.length - 1, i + (e.key === 'ArrowDown' ? 1 : -1)));
      rows.forEach((r, j) => r.classList.toggle('sel', j === i));
      rows[i]?.scrollIntoView({ block: 'nearest' });
    } else if (e.key === 'Enter') {
      (rows[i] ?? rows[0])?.click();
      onEnter?.();
    }
  });
}

/* Mock bar: switch book, turn the tablet. */
document.addEventListener('click', (e) => {
  const b = e.target.closest('[data-book]');
  if (b) {
    S.book = b.dataset.book === 'songbook' ? songbook() : sonata();
    S.page = b.dataset.book === 'songbook' ? 61 : 7;
    S.back = [];
    for (const x of document.querySelectorAll('[data-book]')) x.classList.toggle('on', x === b);
    renderPage();
    document.dispatchEvent(new Event('book'));
    document.dispatchEvent(new Event('page'));
  }
  const r = e.target.closest('[data-rotate]');
  if (r) {
    document.querySelector('.tablet').classList.toggle('portrait');
    r.classList.toggle('on');
    fit();
  }
});

/* Shrinks the tablet to fit narrow browser windows. */
function fit() {
  for (const t of document.querySelectorAll('.tablet')) {
    t.style.zoom = 1;
    t.style.zoom = Math.min(1, (document.documentElement.clientWidth - 48) / (t.offsetWidth + 24));
  }
}
addEventListener('resize', fit);
addEventListener('DOMContentLoaded', () => {
  document.querySelector('.topbar').innerHTML = topbarHTML();
  for (const el of document.querySelectorAll('.sheet')) el.innerHTML = sheetSVG();
  renderPage();
  renderSheet();
  fit();
  document.dispatchEvent(new Event('ready'));
});
