/* Shared data and behaviour for the Face gestures mockups. */

const GESTURES = [
  { id: 'smile', name: 'Smile', icon: 'mood-smile' },
  { id: 'winkL', name: 'Wink left eye', icon: 'eye-closed' },
  { id: 'winkR', name: 'Wink right eye', icon: 'eye-closed' },
  { id: 'turnL', name: 'Turn head left', icon: 'arrow-left' },
  { id: 'turnR', name: 'Turn head right', icon: 'arrow-right' },
  { id: 'up', name: 'Tilt head up', icon: 'arrow-up' },
  { id: 'down', name: 'Tilt head down', icon: 'arrow-down' },
  { id: 'brows', name: 'Raise eyebrows', icon: 'chevrons-up' },
  { id: 'open', name: 'Open mouth', icon: 'mood-surprised' },
  { id: 'lipsL', name: 'Lips to the left', icon: 'arrow-bar-left' },
  { id: 'lipsR', name: 'Lips to the right', icon: 'arrow-bar-right' },
];

/* The reader actions as the app already names them, plus the new on/off. */
const ACTIONS = [
  'Next page', 'Previous page', 'Show / hide controls', 'Start / stop markup',
  'Play / pause audio', 'Start / stop autoscroll', 'Start / stop the metronome',
  'Follow a link, or turn the page', 'Next link, or turn the page',
  'Back along the last link, or turn back', 'Next on-page button',
  'Previous on-page button', 'Go to the first page', 'Go to the last page',
  'Face gestures on / off',
];

/* Every concept starts from the same setup. */
function newSetup() {
  const s = { action: {}, size: {}, hold: {} };
  for (const g of GESTURES) { s.size[g.id] = 3; s.hold[g.id] = 0.25; }
  s.action.turnR = 'Next page';
  s.action.turnL = 'Previous page';
  s.action.brows = 'Start / stop autoscroll';
  return s;
}
const gesture = (id) => GESTURES.find((g) => g.id === id);

/* Where a size (1–6) puts the line on a 0–1 strength meter. */
const sizeLine = (n) => 0.15 + 0.13 * (n - 1);

/* A line-drawn face, already mirrored: the user's left eye is on the left. */
function faceSVG() {
  return `<svg viewBox="0 0 200 240" class="face" aria-hidden="true"><g class="head">
    <ellipse class="skull" cx="100" cy="118" rx="74" ry="94"/>
    <g class="feat">
      <path class="brow brow-l" d="M52 82 q18 -10 36 0"/><path class="brow brow-r" d="M112 82 q18 -10 36 0"/>
      <ellipse class="eye eye-l" cx="70" cy="102" rx="11" ry="7"/><ellipse class="eye eye-r" cx="130" cy="102" rx="11" ry="7"/>
      <path class="nose" d="M100 110 v24 q-6 4 -11 1"/>
      <g class="mouth"><path class="m m-rest" d="M78 168 q22 6 44 0"/>
        <path class="m m-smile" d="M72 160 q28 28 56 0"/><ellipse class="m m-open" cx="100" cy="170" rx="15" ry="15"/></g>
    </g></g></svg>`;
}

/* A page of music: staves with a few note heads (no real score). */
function sheetSVG() {
  let out = '<svg viewBox="0 0 600 848"><g stroke="#262626" fill="#262626">';
  out += '<text x="300" y="70" font-family="Georgia" font-size="28" text-anchor="middle" stroke="none">Etude in A minor</text>';
  for (let s = 0; s < 9; s++) {
    const y = 120 + s * 80;
    for (let l = 0; l < 5; l++) out += `<line x1="50" x2="550" y1="${y + l * 8}" y2="${y + l * 8}" stroke-width="1"/>`;
    for (let n = 0; n < 12; n++) {
      const x = 90 + n * 38, ny = y + ((n * 7 + s * 3) % 9) * 4;
      out += `<ellipse cx="${x}" cy="${ny}" rx="5" ry="3.6" transform="rotate(-20 ${x} ${ny})"/><line x1="${x + 4.5}" x2="${x + 4.5}" y1="${ny}" y2="${ny - 24}" stroke-width="1.2"/>`;
    }
    for (const bx of [210, 360, 550]) out += `<line x1="${bx}" x2="${bx}" y1="${y}" y2="${y + 32}" stroke-width="1.2"/>`;
  }
  return out + '</g></svg>';
}

/* data-set="key:value", data-toggle="key" and data-show="key:value|key:value"
   read and write the dataset of the [data-state] element. */
const stateEl = () => document.querySelector('[data-state]');
function refresh() {
  const s = stateEl().dataset;
  for (const b of document.querySelectorAll('[data-set]')) {
    const [k, v] = b.dataset.set.split(':');
    b.classList.toggle('on', s[k] === v);
  }
  for (const b of document.querySelectorAll('[data-toggle]')) b.classList.toggle('on', s[b.dataset.toggle] === 'on');
  for (const el of document.querySelectorAll('[data-show]')) {
    el.hidden = !el.dataset.show.split('|').some((c) => { const [k, v] = c.split(':'); return s[k] === v; });
  }
  document.dispatchEvent(new Event('state'));
}
document.addEventListener('click', (e) => {
  const b = e.target.closest('[data-set],[data-toggle]');
  if (!b) return;
  const s = stateEl().dataset;
  if (b.dataset.set) { const [k, v] = b.dataset.set.split(':'); s[k] = v; }
  else { const k = b.dataset.toggle; s[k] = s[k] === 'on' ? 'off' : 'on'; }
  refresh();
});

/* Shows html in el for ms; a new one replaces it and restarts the time. */
function flash(el, html, ms = 3000) {
  el.innerHTML = html;
  el.hidden = false;
  el.classList.remove('pop'); void el.offsetWidth; el.classList.add('pop');
  clearTimeout(el._t);
  el._t = setTimeout(() => { el.hidden = true; }, ms);
}

/* Makes every face in the page do gesture id for a moment. */
function act(id, ms = 900) {
  for (const w of document.querySelectorAll('[data-face]')) {
    w.dataset.g = id;
    clearTimeout(w._t);
    w._t = setTimeout(() => { delete w.dataset.g; }, ms);
  }
}

/* The mock bar's Portrait button turns the tablet. */
document.addEventListener('click', (e) => {
  const b = e.target.closest('[data-rotate]');
  if (!b) return;
  document.querySelector('.tablet').classList.toggle('portrait');
  b.classList.toggle('on');
  fit();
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
  for (const el of document.querySelectorAll('[data-face]')) el.innerHTML = faceSVG();
  for (const el of document.querySelectorAll('.sheet')) el.innerHTML = sheetSVG();
  refresh();
  fit();
});
