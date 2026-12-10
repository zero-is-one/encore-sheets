/* Shared bits for the song groups mockups (on top of ../custom-categories/mock.js). */
SCORES.forEach((s, i) => (s.id = i));
const byId = (id) => SCORES[id];

/* Hand-made groups of songs in the sample library. */
const SAMPLE_GROUPS = [
  { id: 'wed', name: 'Wedding gig', color: '#fb7185', ids: [1, 2, 3, 4, 6, 11, 13] },
  { id: 'stu', name: 'Student pieces', color: '#7cc4fa', ids: [0, 7, 8, 12] },
  { id: 'xmas', name: 'Christmas Eve service', color: '#34d399', ids: [3, 9, 10] },
  { id: 'trio', name: 'Trio with Ana', color: '#b79cff', ids: [4, 5, 6, 11] },
];

/* The tablet with the reader behind the panels. */
function tabletHTML(extra = '') {
  return `<div class="frame"><div class="tablet">
    <div class="topbar"><button class="icon-btn"><i class="ti ti-chevron-left"></i></button>
      <div class="t"><b>Nocturne Op. 9 No. 2</b><span>Page 1 of 4</span></div>
      <span id="topslot"></span>
      <button class="icon-btn on"><i class="ti ti-books"></i></button><button class="icon-btn"><i class="ti ti-info-circle"></i></button></div>
    <div class="stage"><div class="sheet"></div></div><div class="dim"></div>
    <div id="pop"></div>${extra}</div></div>`;
}

function navHTML(here) {
  const pages = [['index.html', 'All concepts'], ['1-collections.html', '1 · Collections'], ['2-smart-views.html', '2 · Smart views'], ['3-binders.html', '3 · Binders'], ['4-color-marks.html', '4 · Color marks'], ['5-boards.html', '5 · Boards']];
  return `<nav>${pages.map(([h, t]) => `<a href="${h}" class="${h === here ? 'here' : ''}">${t}</a>`).join('')}</nav>`;
}

/* A score row with a ⋯ button and optional leading/trailing html. */
function rowHTML(s, { lead = '', chips = '', menu = true, attrs = '' } = {}) {
  return `<div class="srow" data-id="${s.id}" ${attrs}>${lead}<div class="thumb"></div><div class="grow"><b>${esc(s.t)}</b><span>${esc(s.c)} · ${esc(s.g)}</span></div><div class="rchips">${chips}</div><span class="min">${s.m} min</span>${menu ? `<button class="icon-btn" data-menu="${s.id}"><i class="ti ti-dots"></i></button>` : ''}</div>`;
}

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
  const maxTop = tab.offsetHeight - m.offsetHeight - 12;
  m.style.top = Math.min(top, maxTop) + 'px';
  if (alignRight) m.style.left = Math.max(12, (a.right - t.left) / z - m.offsetWidth) + 'px';
  else m.style.left = (a.left - t.left) / z + 'px';
  return m;
}
