// Draws the three designs from the state in data.js.

const I = (n, s = 15) => `<svg width="${s}" height="${s}" viewBox="0 0 24 24" aria-hidden="true">${ICONS[n]}</svg>`;
const cap = (t, big) => `<span class="cap${big ? ' big' : ''}">${t.midi ? I('piano', big ? 14 : 11) : ''}${t.label}</span>`;
const chip = (text, act, o = {}) => `<button class="chip${o.am ? ' am' : ''}" data-do="${act}">${o.icon ? I(o.icon, 12) : ''}${text}${o.end ? I(o.end, 10) : ''}${o.x ? `<span class="x">${I('x', 10)}</span>` : ''}</button>`;
const btn = (text, act, soft) => `<button class="btn${soft ? ' soft' : ''}" data-do="${act}">${text}</button>`;
const secs = ms => Math.max(.01, ms / 1000).toFixed(2) + ' s';
const EXPLAIN = 'For a pedal that turns two pages at one press. After a pedal or key runs an action, the same action is ignored for this long. Two quick turns on purpose also count as one, so use the shortest time that works. Previous page right after Next page still works. Pedals and keys only, not touch or face gestures.';

/* What the last press does, with Change and Remove */
function result() {
  const t = S.hit;
  if (!t) return '';
  const does = boundTo(t), lock = locks(t);
  const start = `<div class="res">${cap(t, 1)}${I('arrow_right', 14)}`;
  if (t.score) return `${start}<b>Opens ${t.score}</b></div><div class="t12">MIDI from ${t.device}. To change it, open that score's details › MIDI.</div>`;
  const buttons = lock ? '' : chip(does ? 'Change' : 'Set', 'pick', { am: 1 }) + (does ? chip('Remove', 'remove') : '');
  return `${start}<b class="${does ? '' : 'off'}">${does ? label(does) : 'Not set'}</b>${buttons}</div>`
    + (t.midi ? `<div class="t12">MIDI from ${t.device}</div>` : '')
    + (lock ? lockNote('Locked by Restrictions.', 'This MIDI pedal still works, but you can\'t change or remove it.') : '')
    + (S.picking && !lock ? picker(t, does) : '') + noteHtml();
}
const lockNote = (bold, text) => `<div class="warn lk">${I('lock', 16)}<div><b>${bold}</b> ${text}</div></div>`;
function noteHtml() {
  const n = S.note;
  if (!n) return '';
  if (n.kind === 'ignored') return `<div class="warn"><b>Second press ignored.</b> ${n.t.label} came again after ${secs(n.gap)}. Ignore double presses is set to ${timeName(S.ignore)}.</div>`;
  return `<div class="warn"><b>${n.t.label} came twice, ${secs(n.gap)} apart.</b> If you pressed once, this pedal can turn two pages.<br>${chip('Ignore double presses (0.2 s)', 'ignore:0.2', { am: 1 })}</div>`;
}
function picker(t, does) {
  const open = S.pickGroup;
  const one = a => chip(a.label, 'set:' + a.id, { am: a.id === does });
  const plain = ACTIONS.filter(a => !a.group).map(one);
  const groups = Object.entries(GROUPS).map(([g, [icon, name]]) => chip(name, 'pickGroup:' + g, { icon, end: open === g ? 'chevron_down' : 'chevron_right' }));
  return `<div class="picks"><div class="t12">What should ${t.label} do?</div><div>${[...plain.slice(0, 7), ...groups, ...plain.slice(7)].join('')}</div>${open ? `<div class="in">${ACTIONS.filter(a => a.group === open).map(one).join('')}</div>` : ''}</div>`;
}

/* Setup: the words are the same in all three designs */
function words() {
  const u = S.setup, left = u.step === 'left', name = left ? 'Previous page' : 'Next page';
  if (u.ask) return {
    title: `${u.ask.t.label} is already in use`,
    sub: `It runs “${label(u.ask.does)}”. Use it for ${name} instead, or press a different pedal.`,
    btns: btn(`Use for ${name}`, 'useAsk') + btn('Cancel', 'cancel', 1),
  };
  if (u.same) return {
    title: `That was ${u.same.label} again`,
    sub: 'If you pressed the left pedal twice, press the right one now.',
    more: `<div class="warn"><b>If that was the right pedal,</b> both pedals send the same key, so Encore can't tell them apart. Change the mode on the pedal (its manual shows how), then start again.</div>`,
    btns: btn('Start again', 'setup') + btn('Use it for Next page only', 'useOne', 1) + btn('Cancel', 'cancel', 1),
  };
  if (u.step === 'done') return {
    title: u.changed ? 'Your pedals are set' : 'Your pedals already work',
    sub: u.changed ? 'Press them to try.' : 'Nothing needed changing. Press them to try.',
    btns: btn('Done', 'finish') + (u.changed ? btn('Undo', 'undo', 1) : ''),
  };
  const more = u.locked
    ? lockNote('MIDI setup is locked by Restrictions.', 'That MIDI pedal still does what it\'s set to, but you can\'t set it up here. Keyboard pedals still can be.')
    : u.help ? `<div class="warn"><b>Nothing heard yet. Still listening.</b><ul><li><b>Asleep?</b> Press any pedal to wake it, wait for its light, then press again.</li><li><b>Not paired?</b> Pair it in system Bluetooth. Connect a MIDI pedal under MIDI devices.</li><li><b>Wrong mode?</b> The pedal must send keys or MIDI, not mouse clicks. Its manual shows how to change the mode.</li></ul></div>` : '';
  return {
    title: left ? 'Press your left pedal' : 'Now press your right pedal',
    sub: `It will be ${name}.`, more, btns: btn('Cancel', 'cancel', 1),
  };
}
/* The two pads during setup: small, 'l' or 'xl' */
function pads(size = '') {
  const u = S.setup, done = u.step === 'done';
  const pad = (side, t, name) => {
    const wait = !done && u.step === side && !u.ask;
    const lit = done && t && S.hit?.id === t.id;
    const what = t ? cap(t, size) : `<span>${done ? 'Not used' : wait ? 'Press now' : side === 'left' ? 'Left' : 'Right'}</span>`;
    return `<div class="pad${wait ? ' wait' : ''}${lit ? ' lit' : ''}">${size ? `<strong>${name}</strong>${what}` : `${what}${t ? `<span>${name.replace(' page', '')}</span>` : ''}`}</div>`;
  };
  return `<div class="pedal ${size}">${pad('left', u.left, 'Previous page')}${pad('right', u.right, 'Next page')}</div>`;
}
const leaf = xl => `<div class="leaf${xl ? ' xl' : ''}">${S.setup.tryPage}</div>`;
const isExtra = () => S.hit && ![S.setup.left?.id, S.setup.right?.id].includes(S.hit.id);
/* Done: a press of any other pedal shows what it does, to change it */
const extraPedal = () => isExtra()
  ? `<div class="rule"></div><div class="t12">Another pedal</div>${result()}`
  : `${noteHtml()}<div class="t12">More than two pedals? Press another one to choose what it does.</div>`;

/* Parts all pages share */
function capsOf(id) {
  const l = S.binds[id] ?? [];
  if (!l.length) return '<span class="val">—</span>';
  return `<span class="caps">${l.slice(0, 2).map(t => cap(t)).join('')}${l.length > 2 ? `<span class="cap more">+${l.length - 2}</span>` : ''}</span>`;
}
function editor(id) {
  const bound = (S.binds[id] ?? []).map(t => locks(t) ? `<span class="chip">${I('lock', 11)}${t.label}</span>` : chip(t.label, 'unbind:' + t.id, { x: 1, icon: t.midi && 'piano' }));
  return `<div class="edit">${bound.join('')}${chip(S.capturing === id ? 'Press a pedal or key…' : 'Bind…', 'bind:' + id, { am: 1 })}</div>`;
}
function actionRows(skip = []) {
  const hit = S.hit && boundTo(S.hit), seen = {};
  let h = '';
  for (const a of ACTIONS) {
    if (skip.includes(a.id)) continue;
    if (a.group && !seen[a.group]) {
      seen[a.group] = 1;
      const [icon, name] = GROUPS[a.group];
      h += `<button class="row grp" data-do="group:${a.group}">${I(icon, 16)}<span>${name}</span>${I(S.openGroups[a.group] ? 'chevron_down' : 'chevron_right', 11)}</button>`;
    }
    if (a.group && !S.openGroups[a.group]) continue;
    const open = S.open === a.id;
    h += `<div class="${a.group ? 'sub' : ''}"><button class="row${a.id === hit ? ' hl' : ''}" data-do="open:${a.id}"><span>${a.label}</span>${open ? '' : capsOf(a.id)}${I(open ? 'chevron_down' : 'chevron_right', 11)}</button>${open ? editor(a.id) : ''}</div>`;
  }
  return `<div class="rows">${h}</div>`;
}
const group = (name, body, after = '') => `<div class="group"><div class="lab">${name}</div>${body}${after}</div>`;
const devices = () => group('DEVICES', `<div class="rows"><div class="row ic">${I('bluetooth')}<span>Keyboard pedals (AirTurn, PageFlip…)</span><span class="val">Pair in system Bluetooth</span></div><div class="row ic">${I('plug_connected')}<span>MIDI devices</span><span class="val">Stage controller</span>${I('chevron_right', 11)}</div></div>`);
const keysNote = '<div class="note">Tap an action to add or remove its pedals and keys.</div>';
const pressBox = (extra = '') => `<div class="box" aria-live="polite"><div class="stack"><span class="top">${I('keyboard', 22)}</span><div class="t15">Press a pedal or key</div><div class="t12">See what it does, or change it</div></div>${result()}${extra}</div>`;

/* 1. Everything in the box */
function inTheBox() {
  let box = pressBox(`<div class="rule"></div><div class="foot2"><span>Do both pedals turn forward?</span><button class="link" data-do="setup">Set up left and right pedals</button></div>`);
  if (S.setup) {
    const w = words(), done = S.setup.step === 'done';
    box = `<div class="box" aria-live="polite"><div class="stack"><div class="ask">${w.title}</div><div class="t12">${w.sub}</div></div>${done ? `<div class="try">${pads()}${leaf()}</div>${extraPedal()}` : pads()}${w.more ?? ''}<div class="btns">${w.btns}</div></div>`;
  }
  return box
    + group('DOUBLE PRESSES', `<div class="rows"><button class="row ic" data-do="cycle">${I('clock_pause')}<span>Ignore double presses</span><span class="val">${timeName(S.ignore)}</span>${I('selector', 11)}</button></div>`, `<div class="note">${EXPLAIN}</div>`)
    + group('ACTIONS', actionRows(), keysNote) + devices();
}

/* 2. A picture of the pedal */
function pedalPicture() {
  const main = ['previous', 'next'], does = S.hit && boundTo(S.hit);
  let plate, others = '';
  if (S.setup) {
    const w = words(), done = S.setup.step === 'done';
    plate = `<div class="plate live" aria-live="polite"><div class="mid"><div class="ask">${w.title}</div><div class="t12">${w.sub}</div></div>${pads('l')}${w.more ?? ''}${done ? `<div class="box bare">${extraPedal()}</div>` : ''}<div class="btns">${w.btns}</div></div>`;
  } else {
    const pad = (id, side) => `<button class="pad${does === id ? ' lit' : ''}" data-do="open:${id}"><span>${side}</span><strong>${label(id)}</strong>${capsOf(id)}</button>`;
    plate = `<div class="plate" aria-live="polite"><div class="mid"><div class="t15">Press a pedal and its side lights up</div><div class="foot2" style="margin:0"><span>Wrong side?</span><button class="link" data-do="setup">Set up left and right pedals</button></div></div><div class="pedal l">${pad('previous', 'Left')}${pad('next', 'Right')}</div>${main.includes(S.open) ? `<div><div class="note" style="padding:0 14px 8px">${label(S.open)}. Tap a key to remove it.</div>${editor(S.open)}</div>` : ''}${S.hit ? `<div class="box bare">${result()}</div>` : ''}</div>`;
    const rest = ACTIONS.filter(a => !main.includes(a.id) && S.binds[a.id]?.length);
    others = group('OTHER PEDALS AND KEYS', `<div class="extra">${rest.map(a => `<button class="pad${does === a.id ? ' lit' : ''}" data-do="open:${a.id}">${capsOf(a.id)}<span>${a.label}</span></button>`).join('')}</div>`, '<div class="note">Got a third or fourth pedal? Press it, then tap Set or Change.</div>');
  }
  const seg = `<div class="seg" role="group" aria-label="Ignore double presses">${TIMES.map(t => `<button data-do="ignore:${t}" aria-pressed="${S.ignore === t}">${timeName(t)}</button>`).join('')}</div>`;
  return plate + others + group('IGNORE DOUBLE PRESSES', seg, `<div class="note">${EXPLAIN}</div>`)
    + group('OTHER ACTIONS', actionRows(main), keysNote) + devices();
}

/* 3. Guided pages */
function stepByStep() {
  if (S.page === 'wizard') {
    const w = words(), u = S.setup, n = { left: 1, right: 2, done: 3 }[u.step];
    if (n < 3) return `<div class="wiz" aria-live="polite"><div class="step">Step ${n} of 3</div><div class="stack"><div class="ask">${w.title}</div><div class="t12">${w.sub}</div></div>${pads(w.more ? 'xl low' : 'xl')}${w.more ?? ''}<div class="btns">${w.btns}</div></div>`;
    const sub = u.tuned ? `A second press is now ignored for ${timeName(S.ignore)}. Try again. Does one press turn one page?` : 'Press them to try. Does one press turn one page?';
    const below = isExtra() ? `<div class="box bare">${extraPedal()}</div>` : S.note?.kind === 'ignored' ? noteHtml() : '';
    return `<div class="wiz" aria-live="polite"><div class="step">Step 3 of 3</div><div class="stack"><div class="ask">${w.title}</div><div class="t12">${sub}</div></div>${leaf(1)}${below}<div class="btns">${btn('Yes, done', 'finish')}${S.ignore < .5 ? btn('No, it turns two', 'twoPages', 1) : ''}${u.changed ? btn('Undo', 'undo', 1) : ''}</div>${isExtra() ? '' : '<div class="t12">More than two pedals? Press another one to choose what it does.</div>'}</div>`;
  }
  if (S.page === 'double') {
    const hints = { .2: 'Try this first', .5: 'Quick turns on purpose are lost most often' };
    return `<div class="rows" role="radiogroup" aria-label="Ignore double presses">${TIMES.map(t => `<button class="row" role="radio" aria-checked="${S.ignore === t}" data-do="ignore:${t}"><span>${timeName(t)}</span><span class="val">${hints[t] ?? ''}</span>${S.ignore === t ? `<span style="color:var(--amber)">${I('check', 16)}</span>` : ''}</button>`).join('')}</div><div class="note">${EXPLAIN}</div><div class="box" style="margin-top:20px" aria-live="polite"><div class="stack"><div class="t15">Press your pedal once to test it</div><div class="t12">${S.hit && !S.note ? `${S.hit.label} came once.` : 'See if it comes once or twice'}</div></div>${noteHtml()}</div>`;
  }
  return `<button class="hero" data-do="setup"><span class="pedal mini"><span class="pad"></span><span class="pad"></span></span><span><b>Set up a pedal</b><span>Most pedals work right away. Use this if both turn forward, or if one press turns two pages.</span></span>${I('chevron_right', 16)}</button>${pressBox()}`
    + group('DOUBLE PRESSES', `<div class="rows"><button class="row ic" data-do="page:double">${I('clock_pause')}<span>Ignore double presses</span><span class="val">${timeName(S.ignore)}</span>${I('chevron_right', 11)}</button></div>`)
    + group('ACTIONS', actionRows(), keysNote) + devices();
}
const DRAW = { 1: inTheBox, 2: pedalPicture, 3: stepByStep };
