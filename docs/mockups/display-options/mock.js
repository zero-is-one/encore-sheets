// Shared behaviour for the Display options mockups.
// - Draws a placeholder score into every .sheet.
// - [data-set="key:value"] sets data-key on .tablet and marks the chosen
//   button .on among buttons with the same key (radio).
// - [data-toggle="key"] flips data-key between "on" and "off" (switch);
//   every element with the same data-toggle mirrors it.
// - Scales the tablet to fit the window.
(function () {
  const tablet = document.querySelector('.tablet');

  function staves(seed) {
    let s = seed;
    const rnd = () => ((s = (s * 9301 + 49297) % 233280) / 233280);
    let out = '';
    if (seed === 1) {
      out += '<text x="300" y="58" text-anchor="middle" class="ink" stroke="none" style="font:600 26px Fraunces,serif">Minuet in G</text>';
      out += '<text x="540" y="86" text-anchor="end" class="ink" stroke="none" style="font:13px Inter,sans-serif">J. S. Bach</text>';
    }
    const top = seed === 1 ? 120 : 50;
    for (let sys = 0; sys < 7; sys++) {
      for (let staff = 0; staff < 2; staff++) {
        const y0 = top + sys * 102 + staff * 40;
        for (let l = 0; l < 5; l++) {
          out += `<line class="ink" x1="50" x2="560" y1="${y0 + l * 6}" y2="${y0 + l * 6}" stroke-width=".8"/>`;
        }
        for (let b = 0; b <= 4; b++) {
          const x = 50 + b * 127.5;
          out += `<line class="ink" x1="${x}" x2="${x}" y1="${y0}" y2="${y0 + 24}" stroke-width="1"/>`;
        }
        for (let n = 0; n < 16; n++) {
          if (rnd() < 0.18) continue;
          const x = 66 + n * 31 + (n % 4 === 0 ? 4 : 0);
          const y = y0 + Math.round(rnd() * 8) * 3;
          out += `<ellipse class="ink" cx="${x}" cy="${y}" rx="4.2" ry="3.1" transform="rotate(-20 ${x} ${y})"/>`;
          out += `<line class="ink" x1="${x + 3.8}" x2="${x + 3.8}" y1="${y}" y2="${y - 20}" stroke-width="1"/>`;
        }
      }
      const y0 = top + sys * 102;
      out += `<line class="ink" x1="50" x2="50" y1="${y0}" y2="${y0 + 64}" stroke-width="2"/>`;
    }
    return `<svg viewBox="0 0 600 848">${out}</svg><div class="halfline"></div>`;
  }

  document.querySelectorAll('.sheet').forEach((el, i) => {
    el.innerHTML = staves(i % 3 + 1);
  });

  function sync() {
    document.querySelectorAll('[data-set]').forEach((b) => {
      const [k, v] = b.dataset.set.split(':');
      b.classList.toggle('on', tablet.dataset[k] === v);
    });
    document.querySelectorAll('[data-toggle]').forEach((b) => {
      b.classList.toggle('on', tablet.dataset[b.dataset.toggle] === 'on');
    });
    document.querySelectorAll('[data-show]').forEach((el) => {
      const [k, v] = el.dataset.show.split(':');
      el.hidden = !v.split('|').includes(tablet.dataset[k]);
    });
  }

  document.addEventListener('click', (e) => {
    const set = e.target.closest('[data-set]');
    const tog = e.target.closest('[data-toggle]');
    if (set) {
      const [k, v] = set.dataset.set.split(':');
      // A second tap on an open popover closes it.
      tablet.dataset[k] = set.hasAttribute('data-unset') && tablet.dataset[k] === v ? 'none' : v;
    } else if (tog) {
      const k = tog.dataset.toggle;
      tablet.dataset[k] = tablet.dataset[k] === 'on' ? 'off' : 'on';
    } else {
      return;
    }
    sync();
  });

  function fit() {
    const z = Math.min(1, (window.innerWidth - 72) / 1194);
    tablet.style.zoom = z;
  }
  window.mockSync = sync;
  window.addEventListener('resize', fit);
  fit();
  sync();
})();
