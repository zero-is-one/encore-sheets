/* The Scores popover's list (heading with count, sort, search, Filters,
   filter chips, letter sections, index rail), as one component the
   setlist editor reuses. mode 'add': each row ends in + (or its place in
   the order). mode 'select': checkboxes and an "Add N" bar. */
const browserCSS = `
.sb { display: flex; flex-direction: column; height: 100%; min-height: 0; position: relative; }
.sb .bh { display: flex; align-items: center; gap: 4px; padding: 14px 10px 8px 16px; }
.sb .bt { flex: 1; font: 600 20px var(--serif); white-space: nowrap; }
.sb .bt span { font: 500 13px var(--sans); color: var(--w45); margin-left: 6px; }
.sb .ib { width: 36px; height: 36px; border-radius: 11px; display: grid; place-items: center; color: var(--w80); position: relative; }
.sb .ib:hover { background: var(--w06); }
.sb .ib.on { color: var(--amber); background: var(--amber-soft); }
.sb .ib .ti { font-size: 17px; }
.sb .ib .badge { position: absolute; top: 3px; right: 3px; min-width: 15px; height: 15px; border-radius: 8px; background: var(--amber); color: var(--ink); font-size: 9.5px; font-weight: 700; display: grid; place-items: center; }
.sb .sortdd { height: 32px; padding: 0 10px; border-radius: 10px; background: var(--w06); font-size: 12.5px; color: var(--w80); display: flex; align-items: center; gap: 5px; position: relative; }
.sb .sortdd .ti { font-size: 13px; }
.sb .sortmenu { position: absolute; top: 38px; right: 0; z-index: 30; width: 200px; background: var(--pop); border: 1px solid var(--w12); border-radius: 12px; padding: 6px; box-shadow: 0 18px 50px rgba(0,0,0,.55); }
.sb .sortmenu button { width: 100%; height: 36px; display: flex; align-items: center; gap: 8px; padding: 0 10px; border-radius: 8px; font-size: 13px; text-align: left; }
.sb .sortmenu button:hover { background: var(--w06); }
.sb .sortmenu button .ti { margin-left: auto; color: var(--amber); font-size: 14px; }
.sb .srch { padding: 0 12px 8px 16px; }
.sb .fpanel { margin: 0 12px 8px 16px; padding: 10px 12px; border-radius: 14px; background: var(--w03); border: 1px solid var(--w06); display: flex; flex-direction: column; gap: 8px; }
.sb .fgroup { display: flex; flex-wrap: wrap; gap: 5px; align-items: center; }
.sb .fgroup .lbl { width: 100%; display: flex; align-items: center; gap: 6px; }
.sb .fgroup .lbl::before { content: ''; width: 7px; height: 7px; border-radius: 4px; background: var(--c); }
.sb .fchip { height: 28px; padding: 0 10px; border-radius: 14px; font-size: 12px; background: var(--w06); color: var(--w80); display: inline-flex; align-items: center; gap: 5px; }
.sb .fchip.on { background: color-mix(in srgb, var(--c) 22%, transparent); color: #fff; box-shadow: inset 0 0 0 1px var(--c); }
.sb .fchip .ti { font-size: 11px; }
.sb .active { display: flex; gap: 6px; flex-wrap: wrap; padding: 0 12px 8px 16px; }
.sb .list { flex: 1; overflow: auto; padding: 0 22px 16px 8px; position: relative; }
.sb .sec { position: sticky; top: 0; z-index: 2; background: var(--sbbg, #121318); padding: 6px 10px 4px; font: 600 11px var(--sans); letter-spacing: .1em; color: var(--w45); text-transform: uppercase; }
.sb .brow { display: flex; align-items: center; gap: 11px; height: 54px; padding: 0 6px 0 10px; border-radius: 12px; cursor: grab; user-select: none; }
.sb .brow:hover { background: var(--w05); }
.sb .brow .t { flex: 1; min-width: 0; }
.sb .brow .t b { display: flex; gap: 6px; align-items: center; font-size: 13.5px; font-weight: 600; white-space: nowrap; overflow: hidden; }
.sb .brow .t b em { font-style: normal; overflow: hidden; text-overflow: ellipsis; }
.sb .brow .t span { display: flex; gap: 8px; font-size: 12px; color: var(--w55); white-space: nowrap; overflow: hidden; }
.sb .brow .pg { font-size: 11.5px; color: var(--w45); font-variant-numeric: tabular-nums; }
.sb .brow.in .t b em { color: var(--w60); }
.sb .chk { width: 22px; height: 22px; border-radius: 7px; border: 1.5px solid var(--w30); display: grid; place-items: center; flex: none; }
.sb .chk .ti { font-size: 13px; color: var(--ink); visibility: hidden; }
.sb .brow.picked .chk { background: var(--amber); border-color: var(--amber); }
.sb .brow.picked .chk .ti { visibility: visible; }
.sb .brow.in .chk { background: var(--w12); border-color: transparent; }
.sb .brow.in .chk .ti { visibility: visible; color: var(--w60); }
.sb .inpill { font-size: 10.5px; font-weight: 600; color: var(--emerald); background: rgba(52,211,153,.12); padding: 2px 6px; border-radius: 6px; flex: none; }
.sb .rail { position: absolute; right: 4px; top: 4px; bottom: 4px; width: 16px; display: flex; flex-direction: column; justify-content: space-between; align-items: center; z-index: 3; }
.sb .rail button { font-size: 9.5px; font-weight: 600; color: var(--w45); line-height: 1; padding: 1px 0; width: 16px; }
.sb .rail button.has { color: var(--amber); }
.sb .none { text-align: center; color: var(--w45); font-size: 13px; padding: 30px 0; }
.sb .selbar { margin: 0 10px 10px; padding: 8px 8px 8px 14px; border-radius: 14px; background: var(--pop); border: 1px solid var(--w12); display: flex; align-items: center; gap: 10px; font-size: 13px; box-shadow: 0 -10px 30px rgba(0,0,0,.35); }
.sb .selbar span { flex: 1; color: var(--w80); }
.sb .selbar .amber-btn { height: 38px; font-size: 13px; border-radius: 11px; }
`;
document.head.insertAdjacentHTML('beforeend', `<style>${browserCSS}</style>`);

const SORTS = { title: 'Title', composer: 'Composer', recent: 'Recently played' };

class ScoreBrowser {
  constructor(el, order, opts = {}) {
    this.el = el; this.order = order; this.o = opts;
    this.q = ''; this.sort = 'title'; this.filters = new Set(opts.filters || []); this.searchOpen = false; this.filterOpen = false; this.picked = new Set();
    el.classList.add('sb');
    order.on(() => this.renderList());
    this.render();
  }
  get mode() { return this.o.mode || 'add'; }
  scores() {
    let list = search(this.q).filter((s) => [...this.filters].every((t) => s.tags.includes(t)));
    if (!this.q) {
      if (this.sort === 'title') list = [...list].sort((a, b) => a.title.localeCompare(b.title));
      if (this.sort === 'composer') list = [...list].sort((a, b) => a.composer.localeCompare(b.composer) || a.title.localeCompare(b.title));
      if (this.sort === 'recent') list = [...list].sort((a, b) => ((RECENT.indexOf(a.id) + 99) % 99) - ((RECENT.indexOf(b.id) + 99) % 99) || a.title.localeCompare(b.title));
    }
    return list;
  }
  render() {
    const el = this.el;
    el.innerHTML = `
      <div class="bh"><b class="bt">${this.o.title || 'Scores'}<span class="n"></span></b>
        <button class="sortdd">${SORTS[this.sort]}<i class="ti ti-chevron-down"></i></button>
        <button class="ib s ${this.searchOpen ? 'on' : ''}" title="Search"><i class="ti ti-search"></i></button>
        <button class="ib f ${this.filterOpen ? 'on' : ''}" title="Filters"><i class="ti ti-filter"></i>${this.filters.size ? `<span class="badge">${this.filters.size}</span>` : ''}</button>
        ${this.o.onDone ? '<button class="ib done" title="Close"><i class="ti ti-x"></i></button>' : ''}
      </div>
      ${this.o.sub ? '<div class="at"></div>' : ''}
      ${this.searchOpen ? `<div class="srch"><label class="fld"><i class="ti ti-search"></i><input placeholder="Search title, composer or tag" value="${esc(this.q)}"></label></div>` : ''}
      ${this.filterOpen ? `<div class="fpanel">${GROUPS.map((g) => `<div class="fgroup" style="--c:${g.color}"><span class="lbl">${g.name}</span>${g.tags.map((t) => `<button class="fchip ${this.filters.has(t) ? 'on' : ''}" data-t="${esc(t)}">${esc(t)}</button>`).join('')}</div>`).join('')}</div>` : ''}
      ${this.filters.size && !this.filterOpen ? `<div class="active">${[...this.filters].map((t) => `<button class="fchip on" style="--c:${tagColor(t)}" data-t="${esc(t)}">${esc(t)}<i class="ti ti-x"></i></button>`).join('')}</div>` : ''}
      <div class="list"></div>
      ${this.mode === 'select' ? '<div class="selbar" hidden></div>' : ''}`;
    $('.sortdd', el).onclick = (e) => this.sortMenu(e.currentTarget);
    $('.ib.s', el).onclick = () => { this.searchOpen = !this.searchOpen; if (!this.searchOpen) this.q = ''; this.render(); this.searchOpen && $('.srch input', el).focus(); };
    $('.ib.f', el).onclick = () => { this.filterOpen = !this.filterOpen; this.render(); };
    if (this.o.onDone) $('.ib.done', el).onclick = this.o.onDone;
    const inp = $('.srch input', el);
    if (inp) inp.oninput = () => { this.q = inp.value; this.renderList(); };
    for (const c of $$('.fchip', el)) c.onclick = () => { const t = c.dataset.t; this.filters.has(t) ? this.filters.delete(t) : this.filters.add(t); this.render(); };
    this.renderList();
  }
  sortMenu(btn) {
    if ($('.sortmenu', btn)) return;
    const m = document.createElement('div'); m.className = 'sortmenu';
    m.innerHTML = Object.entries(SORTS).map(([k, l]) => `<button data-k="${k}">${l}${k === this.sort ? '<i class="ti ti-check"></i>' : ''}</button>`).join('');
    btn.append(m);
    for (const b of $$('button', m)) b.onclick = (e) => { e.stopPropagation(); this.sort = b.dataset.k; this.render(); };
    setTimeout(() => document.addEventListener('click', () => m.remove(), { once: true }));
  }
  sectionOf(s) {
    if (this.q || this.sort === 'recent') return null;
    return this.sort === 'composer' ? s.composer : s.title[0].toUpperCase();
  }
  rowHTML(s) {
    const pos = this.order.pos(s.id), inn = pos > 0;
    const lead = this.mode === 'select' ? `<span class="chk"><i class="ti ti-check"></i></span>` : '';
    const tail = this.mode === 'select' ? ''
      : inn ? `<button class="addbtn in" title="Remove from setlist"><i class="ti ti-check"></i>#${pos}</button>`
      : `<button class="addbtn" title="Add to setlist"><i class="ti ti-plus"></i></button>`;
    return `<div class="brow ${inn ? 'in' : ''} ${this.picked.has(s.id) ? 'picked' : ''}" data-id="${s.id}">${lead}${cover(s)}
      <div class="t"><b><em>${hl(s.title, this.q)}</em>${inn && this.mode === 'select' ? `<span class="inpill">#${pos} in setlist</span>` : ''}</b><span>${hl(s.composer, this.q)} ${tagDots(s)}</span></div>
      <span class="pg">${s.pages} p</span>${tail}</div>`;
  }
  renderList() {
    const list = $('.list', this.el); if (!list) return;
    const scores = this.scores();
    $('.bt .n', this.el).textContent = scores.length;
    if (this.o.sub) $('.at', this.el).innerHTML = this.o.sub();
    let html = '', last = null; const letters = new Set();
    for (const s of scores) {
      const sec = this.sectionOf(s);
      if (sec && sec !== last) { html += `<div class="sec" data-sec="${esc(sec[0])}">${esc(sec)}</div>`; letters.add(sec[0].toUpperCase()); last = sec; }
      html += this.rowHTML(s);
    }
    list.innerHTML = html || `<div class="none">No scores match “${esc(this.q)}”.</div>`;
    if (this.sectionOf(SCORES[0]) && !this.o.noRail) {
      const rail = document.createElement('div'); rail.className = 'rail';
      rail.innerHTML = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('').map((l) => `<button class="${letters.has(l) ? 'has' : ''}">${l}</button>`).join('');
      list.parentNode.insertBefore(rail, list.nextSibling);
      $$('.rail', this.el).slice(0, -1).forEach((r) => r.remove());
      for (const b of $$('button', rail)) b.onclick = () => {
        const sec = $$('.sec', list).find((x) => x.dataset.sec >= b.textContent); sec && (list.scrollTop = sec.offsetTop);
      };
    } else $$('.rail', this.el).forEach((r) => r.remove());
    for (const row of $$('.brow', list)) {
      const id = +row.dataset.id;
      if (this.mode === 'select') {
        row.onclick = () => { if (this.order.has(id)) return; this.picked.has(id) ? this.picked.delete(id) : this.picked.add(id); this.renderList(); };
      } else {
        $('.addbtn', row).onclick = () => (this.order.has(id) ? this.order.removeScore(id) : this.order.add(id, this.o.insertAt ? this.o.insertAt() : undefined));
        if (this.o.drag !== false) dragToOrder(row, id, this.order);
      }
    }
    const bar = $('.selbar', this.el);
    if (bar) {
      bar.hidden = !this.picked.size;
      const at = this.o.insertLabel ? this.o.insertLabel() : 'at the end';
      bar.innerHTML = `<span>${this.picked.size} selected · adds ${at}</span><button class="soft-btn clr">Clear</button><button class="amber-btn add"><i class="ti ti-playlist-add"></i>Add ${this.picked.size}</button>`;
      if (this.picked.size) {
        $('.clr', bar).onclick = () => { this.picked.clear(); this.renderList(); };
        $('.add', bar).onclick = () => {
          let i = this.o.insertAt ? this.o.insertAt() : this.order.entries.length;
          const n = this.picked.size;
          for (const id of this.picked) this.order.add(id, i++);
          this.picked.clear(); this.renderList();
          toast(`Added ${n} score${n > 1 ? 's' : ''}`);
          this.o.onAdded && this.o.onAdded();
        };
      }
    }
  }
}
