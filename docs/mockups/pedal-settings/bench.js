// The bench around the pretend app: design tabs, the pretend pedal, jumps
// to each state, and clicks.

const SIZES = { portrait: ['Tablet portrait', 768, 1024], landscape: ['Tablet landscape', 1024, 768], narrow: ['Narrow window', 400, 740] };
const DESIGNS = {
  1: ['In the box', 'Setup, keys and MIDI in one box', 'The smallest change, and everything answers in the same place.', 'The box holds a lot, so it grows and pushes the list down.'],
  2: ['Pedal picture', 'The page is a drawing of your pedal', 'You see what each side does, and a wrong side lights up right away.', 'It assumes a two-sided pedal, which isn\'t what keyboard or one-switch users have.'],
  3: ['Step by step', 'Full pages that walk you through', 'Big text you can read from the music stand, and setup also checks for double presses.', 'The most to build, for something most pedals don\'t need.'],
};
const only = +document.body.dataset.only || 0;
const app = document.querySelector('#app');
const NAV = [['adjustments', 'General'], ['arrows_left_right', 'Page turning'], ['palette', 'Display'], ['brush', 'Annotation'], ['stack_2', 'Setting presets'], ['accessible', 'Accessibility'], ['shield_lock', 'Restrictions'], ['database', 'Storage']];
const PAGES = { main: ['Page turning', 'Page turners and shortcuts'], wizard: ['Page turners and shortcuts', 'Set up a pedal'], double: ['Page turners and shortcuts', 'Ignore double presses'] };

function bench() {
  const on = (a, b) => `aria-pressed="${a === b}"`;
  const d = DESIGNS[S.design];
  const tabs = only ? '' : `<div class="tabs">${Object.entries(DESIGNS).map(([i, x]) => `<button data-do="design:${i}" ${on(+i, S.design)}><b>${i}. ${x[0]}</b><span>${x[1]}</span></button>`).join('')}</div>`;
  const sizes = Object.entries(SIZES).map(([k, x]) => `<button data-do="size:${k}" ${on(k, S.size)}>${x[0]}</button>`).join('');
  const jumps = Object.entries(JUMPS).map(([k, x]) => `<button data-do="jump:${k}" ${on(k, S.jump)}>${x}</button>`).join('');
  const feet = ['Left pedal', 'Right pedal', ...(S.four ? ['3rd', '4th'] : [])].map((n, i) => `<button class="foot" data-foot="${i + 1}">${n}</button>`).join('');
  const modes = Object.entries(MODES).map(([k, x]) => `<option value="${k}" ${k === S.mode ? 'selected' : ''}>${x[0]}</option>`).join('');
  const flags = { four: 'Four pedals', bouncy: 'Bounces', locked: 'Connections locked' };
  return `<div class="bench">${tabs}<p class="why"><b>Good:</b> ${d[2]}<br><b>Bad:</b> ${d[3]}</p>
<div class="line">${sizes}</div><div class="line"><span>Jump to</span>${jumps}</div>
<div class="sim">${feet}<div class="line"><label>Sends <select data-mode>${modes}</select></label>${Object.entries(flags).map(([k, x]) => `<button data-do="flag:${k}" ${on(S[k], true)}>${x}</button>`).join('')}</div></div></div>`;
}
function screen() {
  const [, w, h] = SIZES[S.size], [back, title] = PAGES[S.page];
  const nav = NAV.map(([i, n], k) => `<div class="nav${k === 1 ? ' on' : ''}">${I(i)}${n}</div>`).join('');
  return `<div class="fit"><div class="screen ${S.size}" style="width:${w}px;height:${h}px;zoom:${Math.min(1, app.clientWidth / w)}"><div class="paper"></div><div class="scrim"><div class="card"><div class="head"><div><div class="eyebrow">ENCORE SHEETS</div><div class="serif">Settings</div></div><span class="round">${I('x', 14)}</span></div>
<div class="split" style="height:${Math.min(600, h - 132)}px"><div class="side">${nav}</div><div class="detail"><button class="nav" data-do="back">${I('chevron_left')}${back}</button><div class="serif">${title}</div><div class="scroll">${DRAW[S.design]()}</div></div></div></div></div>
${S.toast ? `<div class="toast" role="status">${S.toast}</div>` : ''}</div></div>`;
}
function render(top) {
  const keep = top ? 0 : app.querySelector('.scroll')?.scrollTop ?? 0;
  const focus = document.activeElement?.dataset?.do;
  app.innerHTML = bench() + screen();
  app.querySelector('.scroll').scrollTop = keep;
  if (focus) [...app.querySelectorAll('[data-do]')].find(b => b.dataset.do === focus)?.focus({ preventScroll: true });
}

const toggled = (a, b) => a === b ? null : b;
const DO = {
  design(v) { S.design = +v; jump(S.jump ?? 'start'); },
  size(v) { S.size = v; },
  jump(v) { jump(v); },
  flag(v) { S[v] = !S[v]; S.jump = null; },
  setup() { startSetup(); S.jump = null; render(true); },
  cancel() { endSetup('Canceled. Nothing was changed.'); },
  finish() { endSetup(); },
  undo() { S.binds = S.setup.before; endSetup('Your pedals are back as they were.'); },
  useAsk() { accept(S.setup.ask.t); },
  useOne() { const u = S.setup; u.left = null; u.right = u.same; u.same = null; finish(); },
  twoPages() { S.ignore = TIMES[TIMES.indexOf(S.ignore) + 1]; S.setup.tuned = true; S.note = null; S.ran = {}; },
  pick() { S.picking = !S.picking; },
  pickGroup(v) { S.pickGroup = toggled(S.pickGroup, v); },
  set(v) { bind(v, S.hit); S.picking = false; },
  remove() { unbind(S.hit.id); S.picking = false; },
  open(v) { S.open = toggled(S.open, v); S.capturing = null; },
  group(v) { S.openGroups[v] = !S.openGroups[v]; },
  bind(v) { S.capturing = toggled(S.capturing, v); },
  unbind(v) { unbind(v); },
  ignore(v) { S.ignore = +v; S.note = null; S.ran = {}; },
  cycle() { S.ignore = TIMES[(TIMES.indexOf(S.ignore) + 1) % TIMES.length]; },
  page(v) { S.page = v; S.hit = null; S.note = null; render(true); },
  back() { if (S.setup) DO.cancel(); else S.page = 'main'; },
};
function stomp(t) {
  const stay = S.capturing;
  S.jump = null; press(t); render(!stay);
}
app.addEventListener('click', e => {
  const foot = e.target.closest('[data-foot]');
  if (foot) {
    const t = MODES[S.mode][foot.dataset.foot], at = now();
    stomp(t);
    if (S.bouncy) setTimeout(() => { press(t, at + 80); render(); }, 80);
    return;
  }
  const b = e.target.closest('[data-do]');
  if (!b) return;
  const [, name, arg] = b.dataset.do.match(/^(\w+):?(.*)$/);
  DO[name](arg); render();
});
app.addEventListener('change', e => {
  if (!('mode' in e.target.dataset)) return;
  S.mode = e.target.value; S.jump = null; render();
});

// A real pedal or keyboard works too, while the page has focus.
const NAMES = { ' ': 'Space', ArrowLeft: '←', ArrowRight: '→', ArrowUp: '↑', ArrowDown: '↓', PageUp: 'PgUp', PageDown: 'PgDn' };
document.addEventListener('keydown', e => {
  if (e.key === 'Escape' && S.setup) { DO.cancel(); return render(); }
  if (e.repeat || e.ctrlKey || e.metaKey || e.altKey || ['Tab', 'Escape', 'Shift'].includes(e.key)) return;
  if (e.target.matches('select, a') || (e.target.matches('button:focus-visible') && [' ', 'Enter'].includes(e.key))) return;
  e.preventDefault();
  stomp(key(NAMES[e.key] ?? (e.key.length === 1 ? e.key.toUpperCase() : e.key)));
});
let width = 0;
new ResizeObserver(() => { if (app.clientWidth !== width) { width = app.clientWidth; render(); } }).observe(app);
S = fresh(); S.design = only || 1; jump('start');
