/* Shared behaviour for the Scroll steps mockups: a score in Fit width,
   pages one under another, that can be moved by script. No real music:
   staves with a few note heads, laid out so the gaps between lines of
   music are known. */

const PAGE_W = 600, PAGE_H = 848;

/* Where each line of music (system) sits on a page, in page units. */
function pageSystems(i) {
  const first = i === 0 ? 132 : 56;
  const spacing = [96, 108, 92, 100][i % 4];
  const out = [];
  for (let top = first; top + 64 <= PAGE_H - 30; top += spacing) out.push({ top, bottom: top + 64 });
  return out;
}

function sheetSVG(i, title) {
  let out = `<svg viewBox="0 0 ${PAGE_W} ${PAGE_H}"><g stroke="#262626" fill="#262626">`;
  if (i === 0) out += `<text x="300" y="72" font-family="Georgia" font-size="28" text-anchor="middle" stroke="none">${title}</text>`;
  let seed = 7 + i * 31;
  const rnd = () => (seed = (seed * 9301 + 49297) % 233280) / 233280;
  pageSystems(i).forEach((s, n) => {
    const y = s.top + 16;
    for (let l = 0; l < 5; l++) out += `<line x1="50" x2="550" y1="${y + l * 8}" y2="${y + l * 8}" stroke-width="1"/>`;
    out += `<line x1="50" x2="50" y1="${y}" y2="${y + 32}" stroke-width="1.5"/><line x1="550" x2="550" y1="${y}" y2="${y + 32}" stroke-width="1.5"/>`;
    for (const bx of [175, 300, 425]) out += `<line x1="${bx}" x2="${bx}" y1="${y}" y2="${y + 32}" stroke-width="1"/>`;
    for (let x = 80; x < 540; x += 28 + Math.floor(rnd() * 12)) {
      const ny = y - 4 + Math.floor(rnd() * 11) * 4;
      const up = ny > y + 16;
      out += `<ellipse cx="${x}" cy="${ny}" rx="5.5" ry="4" transform="rotate(-20 ${x} ${ny})"/>`;
      out += `<line x1="${x + (up ? 5 : -5)}" x2="${x + (up ? 5 : -5)}" y1="${ny}" y2="${ny + (up ? -24 : 24)}" stroke-width="1.2"/>`;
    }
    out += `<text x="34" y="${y + 12}" font-family="Georgia" font-size="11" stroke="none" fill="#888">${n + 1 + i * 10}</text>`;
  });
  return out + '</g></svg>';
}

class ScoreStrip {
  constructor(view, { pages = 3, title = 'Etude in A minor', onMove } = {}) {
    this.view = view;
    this.count = pages;
    this.title = title;
    this.onMove = onMove || (() => {});
    this.y = 0;
    this.moving = null;
    this.strip = document.createElement('div');
    this.strip.className = 'strip';
    view.appendChild(this.strip);
    this.kept = document.createElement('div');
    this.kept.className = 'kept';
    this.kept.innerHTML = '<span>Still on screen</span>';
    view.appendChild(this.kept);
    this.layout();
  }

  /* Pages as wide as the view allows, 16 px apart. */
  layout() {
    const w = this.view.clientWidth;
    this.H = this.view.clientHeight;
    this.pageW = Math.min(w - 48, 820);
    this.scale = this.pageW / PAGE_W;
    this.pageH = PAGE_H * this.scale;
    this.gap = 16;
    const x = (w - this.pageW) / 2;
    this.strip.innerHTML = '';
    this.pageEls = [];
    for (let i = 0; i < this.count; i++) {
      const el = document.createElement('div');
      el.className = 'pg';
      Object.assign(el.style, { left: x + 'px', top: this.pageTop(i) + 'px', width: this.pageW + 'px', height: this.pageH + 'px' });
      el.innerHTML = sheetSVG(i, this.title) + `<div class="pnum">${i + 1}</div>`;
      this.strip.appendChild(el);
      this.pageEls.push(el);
    }
    this.max = this.pageTop(this.count - 1) + this.pageH + this.gap - this.H;
    this.jump(Math.min(this.y, this.max));
  }

  pageTop(i) { return this.gap + i * (this.pageH + this.gap); }
  pageBottom(i) { return this.pageTop(i) + this.pageH; }

  /* Every line of music in strip pixels. */
  systems() {
    const out = [];
    for (let i = 0; i < this.count; i++) {
      for (const s of pageSystems(i)) {
        out.push({ page: i, top: this.pageTop(i) + s.top * this.scale, bottom: this.pageTop(i) + s.bottom * this.scale });
      }
    }
    return out;
  }

  /* The page under the middle of the screen. */
  pageAt(y = this.y) {
    const mid = y + this.H / 2;
    for (let i = 0; i < this.count; i++) if (mid < this.pageBottom(i) + this.gap) return i;
    return this.count - 1;
  }

  /* Green bands over the gaps between lines of music. */
  markGaps(on) {
    this.pageEls.forEach((el, i) => {
      el.querySelectorAll('.gap-mark').forEach((m) => m.remove());
      if (!on) return;
      const sys = pageSystems(i);
      sys.forEach((s, n) => {
        const from = n === 0 ? Math.max(0, s.top - 30) : sys[n - 1].bottom;
        const m = document.createElement('div');
        m.className = 'gap-mark';
        Object.assign(m.style, { top: from * this.scale + 'px', height: (s.top - from) * this.scale + 'px' });
        el.appendChild(m);
      });
    });
  }

  jump(y) {
    this.y = Math.max(0, Math.min(this.max, y));
    this.strip.style.transition = 'none';
    this.strip.style.transform = `translateY(${-this.y}px)`;
    this.onMove(this);
  }

  /* Animates to [y]; resolves when it gets there or is stopped. */
  moveTo(y, ms = 450, ease = 'cubic-bezier(.3,.7,.3,1)') {
    const from = this.y;
    const to = Math.max(0, Math.min(this.max, y));
    this.stop();
    this.y = to;
    this.strip.getBoundingClientRect();
    this.strip.style.transition = `transform ${ms}ms ${ease}`;
    this.strip.style.transform = `translateY(${-to}px)`;
    return new Promise((done) => {
      const t = setTimeout(() => { this.moving = null; this.onMove(this); done(true); }, ms);
      this.moving = { t, done };
      this.onMove(this);
    }).then((r) => (r ? { from, to } : null));
  }

  stop() {
    if (!this.moving) return;
    clearTimeout(this.moving.t);
    const m = new DOMMatrix(getComputedStyle(this.strip).transform);
    const done = this.moving.done;
    this.moving = null;
    this.jump(-m.m42);
    done(false);
  }

  /* Shows which part of the screen before a move is still in view. */
  showKept(from, to) {
    const top = Math.max(from, to), bottom = Math.min(from, to) + this.H;
    if (bottom - top < 4) return;
    Object.assign(this.kept.style, { top: top - to + 'px', height: bottom - top + 'px' });
    const pct = Math.round(((bottom - top) / this.H) * 100);
    this.kept.querySelector('span').textContent = `${pct}% of the last screen still in view`;
    this.kept.classList.add('show');
    clearTimeout(this.keptT);
    this.keptT = setTimeout(() => this.kept.classList.remove('show'), 1400);
  }
}

function flash(el, html, ms = 1800) {
  el.innerHTML = html;
  el.hidden = false;
  clearTimeout(el._t);
  el._t = setTimeout(() => (el.hidden = true), ms);
}

/* Settings › Page turning, as it is today, with [extra] rows added. */
function pageTurningRows(extra = '') {
  return `
    <div class="eyebrow">Page turning</div>
    <div class="group">
      <div class="row"><i class="ti ti-hand-finger"></i><div class="grow">Gestures</div><span class="val"><i class="ti ti-chevron-right"></i></span></div>
      <div class="row"><i class="ti ti-command"></i><div class="grow">Page turners and shortcuts</div><span class="val"><i class="ti ti-chevron-right"></i></span></div>
      ${extra}
      <div class="row"><i class="ti ti-files"></i><div class="grow">Page transitions</div><span class="val">Slide</span></div>
      <div class="row"><i class="ti ti-list-details"></i><div class="grow">Flip between scores</div><span class="val">Setlists</span></div>
    </div>`;
}
