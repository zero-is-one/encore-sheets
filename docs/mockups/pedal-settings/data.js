// The mockup's pretend app: actions, what each pedal sends, and how a press
// is handled. The three designs (designs.js) only draw this state.

const GROUPS = { tools: ['tool', 'Open a tool'], tabs: ['browser', 'Tabs'] };
const ACTIONS = [
  ['next', 'Next page'], ['previous', 'Previous page'],
  ['controls', 'Show / hide controls'], ['markup', 'Start / stop markup'],
  ['audio', 'Play / pause audio'], ['autoscroll', 'Start / stop autoscroll'],
  ['metronome', 'Start / stop the metronome'],
  ...['Tuner', 'Tone', 'Metronome', 'Audio', 'Notes', 'Record a take', 'Piano', 'Search',
    'Find in score', 'Crop', 'Buttons', 'Share', 'Present', 'Ensemble'].map(n => ['t' + n, n, 'tools']),
  ...['Next tab', 'Previous tab', 'New tab', 'Close tab'].map(n => ['b' + n, n, 'tabs']),
  ['jump', 'Follow a link, or turn the page'], ['nextLink', 'Next link, or turn the page'],
  ['prevLink', 'Back along the last link, or turn back'],
  ['nextButton', 'Next on-page button'], ['prevButton', 'Previous on-page button'],
  ['pageTop', 'Top of this page'], ['pageBottom', 'Bottom of this page'],
  ['scoreStart', 'Go to the first page'], ['scoreEnd', 'Go to the last page'],
  ['nextScore', 'Next score'], ['prevScore', 'Previous score'], ['display', 'Display options'],
].map(([id, label, group]) => ({ id, label, group }));
const label = id => ACTIONS.find(a => a.id === id).label;

const key = k => ({ id: k, label: k });
const midi = (cc, extra) => ({ id: 'cc' + cc, label: `CC ${cc} · ch 1`, midi: true, device: 'Stage controller', ...extra });

// What the pretend pedal sends: left, right, third, fourth.
const MODES = {
  space: ['Space / Enter', key('Space'), key('Enter'), key('←'), key('→')],
  updown: ['↑ / ↓', key('↑'), key('↓'), key('←'), key('→')],
  leftright: ['← / →', key('←'), key('→'), key('↑'), key('↓')],
  page: ['PgUp / PgDn', key('PgUp'), key('PgDn'), key('←'), key('→')],
  same: ['Space on both', key('Space'), key('Space'), key('←'), key('→')],
  home: ['Home / End', key('Home'), key('End'), key('←'), key('→')],
  midi: ['MIDI', midi(64), midi(65), midi(66), midi(67)],
};
const TIMES = [0, .2, .3, .5];
const timeName = t => t ? t + ' s' : 'Off';

let S;
const fresh = () => ({
  design: S?.design ?? 1, size: S?.size ?? 'portrait',
  mode: 'space', bouncy: false, four: false, locked: false,
  binds: {
    next: [key('→'), key('↓'), key('PgDn'), key('Space'), key('Enter'), midi(64)],
    previous: [key('←'), key('↑'), key('PgUp')],
    pageTop: [key('Home')], pageBottom: [key('End')],
  },
  ignore: 0, ran: {}, last: null, note: null,
  hit: null, picking: false, pickGroup: null,
  setup: null, page: 'main', open: null, openGroups: {}, capturing: null, toast: null,
});

const now = () => performance.now();
const copy = o => JSON.parse(JSON.stringify(o));
const boundTo = t => Object.keys(S.binds).find(a => S.binds[a].some(b => b.id === t.id));
const locks = t => !!t?.midi && S.locked;

function unbind(id) { for (const a in S.binds) S.binds[a] = S.binds[a].filter(b => b.id !== id); }
function bind(action, t) { unbind(t.id); (S.binds[action] ??= []).push(t); }

let toastTimer, helpTimer;
function toast(text) {
  S.toast = text;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { S.toast = null; render(); }, 4000);
}

/* Setup */
function startSetup() {
  S.setup = { step: 'left' }; S.last = null;
  S.hit = null; S.picking = false; S.note = null; S.open = null; S.capturing = null;
  if (S.design === 3) S.page = 'wizard';
  waitForPress();
}
function waitForPress() {
  clearTimeout(helpTimer);
  helpTimer = setTimeout(() => {
    const u = S.setup;
    if (u && u.step !== 'done' && !u.ask && !u.same) { u.help = true; render(); }
  }, 10000);
}
function endSetup(message) {
  clearTimeout(helpTimer);
  S.setup = null; S.page = 'main'; S.hit = null; S.picking = false; S.note = null;
  if (message) toast(message);
}
function accept(t) {
  const u = S.setup;
  u.ask = null; u.same = null;
  if (u.step === 'left') { u.left = t; u.step = 'right'; return waitForPress(); }
  u.right = t;
  finish();
}
function finish() {
  const u = S.setup;
  clearTimeout(helpTimer);
  u.before = copy(S.binds);
  for (const [t, action] of [[u.left, 'previous'], [u.right, 'next']]) {
    if (t && boundTo(t) !== action) { bind(action, t); u.changed = true; }
  }
  u.step = 'done'; u.tryPage = 4; S.hit = null; S.ran = {}; u.doneAt = S.last?.at;
}
function setupPress(t, gap) {
  const u = S.setup;
  if (gap < 300) return; // a bounce is not a second pedal
  u.help = false; u.locked = false; u.ask = null; u.same = null;
  if (locks(t)) { u.locked = true; return; }
  if (u.step === 'right' && u.left.id === t.id) { u.same = t; return; }
  const does = boundTo(t);
  if (does && does !== 'next' && does !== 'previous') { u.ask = { t, does }; return; }
  accept(t);
}

/* One press of a pedal or key */
function press(t, at = now()) {
  const gap = S.last?.id === t.id ? at - S.last.at : Infinity;
  S.last = { id: t.id, at };
  if (S.capturing) {
    if (locks(t)) toast('MIDI setup is locked by Restrictions.');
    else bind(S.capturing, t);
    S.capturing = null; return;
  }
  if (S.setup && S.setup.step !== 'done') return setupPress(t, gap);
  if (S.setup && t.id === S.setup.right.id && at - S.setup.doneAt < 300) return; // the last setup press bouncing

  const does = boundTo(t);
  const ignored = does && S.ignore && at - (S.ran[does] ?? -1e9) < S.ignore * 1000;
  S.note = ignored ? { kind: 'ignored', t, gap: at - S.ran[does] }
    : gap < 150 && !t.score ? { kind: 'bounce', t, gap } : null;
  if (S.hit?.id !== t.id) S.picking = false;
  S.hit = t;
  if (ignored) return;
  if (does) S.ran[does] = at;
  if (S.setup) {
    if (does === 'next') S.setup.tryPage++;
    if (does === 'previous') S.setup.tryPage = Math.max(1, S.setup.tryPage - 1);
  }
}

/* Jump straight to a state */
const JUMPS = {
  start: 'Start', left: 'Waiting: left', right: 'Waiting: right', done: 'Done, try it',
  same: 'Same key twice', used: 'Already used', help: 'Nothing heard', four: 'Four pedals',
  midi: 'MIDI press', midiNew: 'MIDI, not set', midiLocked: 'MIDI locked', midiScore: 'MIDI opens a score',
  bounce: 'Pedal bounces', ignoring: 'Double press ignored',
};
function jump(name) {
  S = fresh(); S.jump = name; clearTimeout(helpTimer);
  let at = now() - 60000;
  const tap = i => press(MODES[S.mode][i], at += 1000);
  if (['left', 'right', 'done', 'same', 'used', 'help', 'four'].includes(name)) {
    S.mode = { same: 'same', used: 'home', four: 'updown' }[name] ?? 'space';
    startSetup();
    if (name !== 'left' && name !== 'help') tap(1);
    if (['done', 'same', 'four'].includes(name)) tap(2);
    if (name === 'help') S.setup.help = true;
    if (name === 'four') { S.four = true; tap(3); }
  }
  if (name.startsWith('midi')) {
    S.mode = 'midi'; S.locked = name === 'midiLocked';
    if (name === 'midiScore') press(midi(20, { score: 'Clair de lune' }), at);
    else tap(name === 'midiNew' ? 2 : 1);
  }
  if (name === 'bounce' || name === 'ignoring') {
    S.mode = 'updown'; S.bouncy = true;
    if (name === 'ignoring') S.ignore = .2;
    tap(2); press(MODES.updown[2], at + 80);
  }
  render(true);
}
