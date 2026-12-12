// Stand-in IMSLP catalogue for the mockups. Files, numbers and counts are made up.
const WORKS = [
  { id: 'chopin-op9', title: 'Nocturnes, Op.9', composer: 'Chopin, Frédéric', key: 'B♭ minor · E♭ major · B major', cat: 'Op.9 ; B.54', year: '1830–32', instr: 'Piano', genre: 'Nocturnes', pieces: ['No.1 in B♭ minor', 'No.2 in E♭ major', 'No.3 in B major'],
    files: [
      { id: '00412', kind: 'score', name: 'Complete score', ed: 'Ed. Carl Mikuli', pub: 'Kistner, 1879', pages: 18, mb: 3.4, lic: 'pd', dl: 41200 },
      { id: '02233', kind: 'score', name: 'Complete score', ed: 'Ed. Ignacy Paderewski', pub: 'Fryderyk Chopin Institute, 1949', pages: 22, mb: 5.1, lic: 'nus', dl: 18900 },
      { id: '10871', kind: 'score', name: 'No.2 only', ed: 'First edition', pub: 'Kistner, 1833', pages: 6, mb: 1.2, lic: 'pd', dl: 22400 },
      { id: '35510', kind: 'arr', name: 'No.2 for cello and piano', ed: 'Arr. David Popper', pub: 'Hamburg: Rahter, 1880', pages: 9, mb: 1.9, lic: 'pd', dl: 7100 },
      { id: '58816', kind: 'arr', name: 'No.2 for guitar', ed: 'Arr. Francisco Tárrega', pub: 'Manuscript, 1906', pages: 3, mb: 0.6, lic: 'pd', dl: 5300 },
      { id: '61002', kind: 'arr', name: 'No.2 for string quartet', ed: 'Arr. by a contributor', pub: 'Typeset, 2019', pages: 14, mb: 0.8, lic: 'cc', dl: 1900 }
    ] },
  { id: 'chopin-b49', title: 'Nocturne in C♯ minor, B.49', composer: 'Chopin, Frédéric', key: 'C♯ minor', cat: 'B.49 ; KK IVa/16', year: '1830', instr: 'Piano', genre: 'Nocturnes', pieces: [],
    files: [
      { id: '03102', kind: 'score', name: 'Complete score', ed: 'First edition', pub: 'Paris: Lemoine, 1875', pages: 4, mb: 0.9, lic: 'pd', dl: 30100 },
      { id: '44190', kind: 'arr', name: 'For violin and piano', ed: 'Arr. Nathan Milstein', pub: 'New York: Fischer, 1954', pages: 8, mb: 1.4, lic: 'nus', dl: 6200 }
    ] },
  { id: 'field-noct', title: 'Nocturnes', composer: 'Field, John', key: 'Various', cat: 'H.24–H.59', year: '1812–36', instr: 'Piano', genre: 'Nocturnes', pieces: ['No.1 in E♭ major', 'No.2 in C minor', 'No.5 in B♭ major'],
    files: [
      { id: '01877', kind: 'score', name: 'Complete (18 nocturnes)', ed: 'Ed. Franz Liszt', pub: 'Schuberth, 1859', pages: 76, mb: 9.8, lic: 'pd', dl: 9900 }
    ] },
  { id: 'faure-noct', title: 'Nocturnes', composer: 'Fauré, Gabriel', key: 'Various', cat: 'Op.33 · 36 · 37 · 63 · 74 · 84 · 97 · 99 · 104 · 107 · 119', year: '1875–1921', instr: 'Piano', genre: 'Nocturnes', pieces: ['No.1 in E♭ minor', 'No.4 in E♭ major', 'No.6 in D♭ major'],
    files: [
      { id: '05520', kind: 'score', name: 'Nos.1–3, Op.33', ed: 'First edition', pub: 'Hamelle, 1883', pages: 21, mb: 2.6, lic: 'pd', dl: 4100 }
    ] },
  { id: 'satie-gym', title: 'Gymnopédies', composer: 'Satie, Erik', key: 'D major · …', cat: '—', year: '1888', instr: 'Piano', genre: 'Pieces', pieces: ['No.1 Lent et douloureux', 'No.2 Lent et triste', 'No.3 Lent et grave'],
    files: [
      { id: '02001', kind: 'score', name: 'Complete score', ed: 'First edition', pub: 'Paris: Dupré, 1888', pages: 9, mb: 1.6, lic: 'pd', dl: 88000 },
      { id: '20311', kind: 'arr', name: 'Nos.1 and 3 for orchestra', ed: 'Orch. Claude Debussy', pub: 'Baudoux, 1898', pages: 16, mb: 2.9, lic: 'pd', dl: 7700 },
      { id: '20312', kind: 'parts', name: 'Nos.1 and 3, orchestral parts', ed: 'Orch. Claude Debussy', pub: 'Baudoux, 1898', pages: 32, mb: 4.4, lic: 'pd', dl: 2100 }
    ] },
  { id: 'bach-cello', title: 'Cello Suites, BWV 1007–1012', composer: 'Bach, Johann Sebastian', key: 'G major · D minor · C major · E♭ major · C minor · D major', cat: 'BWV 1007–1012', year: 'c.1720', instr: 'Cello', genre: 'Suites', pieces: ['Suite No.1 in G major', 'Suite No.2 in D minor', 'Suite No.3 in C major'],
    files: [
      { id: '00151', kind: 'score', name: 'Complete score', ed: 'Bach-Gesellschaft Ausgabe', pub: 'Breitkopf & Härtel, 1879', pages: 48, mb: 6.2, lic: 'pd', dl: 61000 },
      { id: '00152', kind: 'score', name: 'Manuscript copy (A. M. Bach)', ed: 'Manuscript', pub: 'c.1730', pages: 44, mb: 22.1, lic: 'pd', dl: 15200 }
    ] },
  { id: 'debussy-clair', title: 'Suite bergamasque', composer: 'Debussy, Claude', key: 'Various', cat: 'L.75', year: '1890, rev.1905', instr: 'Piano', genre: 'Suites', pieces: ['Prélude', 'Menuet', 'Clair de lune', 'Passepied'],
    files: [
      { id: '01303', kind: 'score', name: 'Complete score', ed: 'First edition', pub: 'Paris: Fromont, 1905', pages: 28, mb: 3.8, lic: 'pd', dl: 120400 },
      { id: '01304', kind: 'score', name: 'Clair de lune only', ed: 'First edition', pub: 'Paris: Fromont, 1905', pages: 7, mb: 1.1, lic: 'pd', dl: 98000 }
    ] }
];

const COMPOSERS = [
  { name: 'Bach, Johann Sebastian', life: '1685–1750', works: 1128 },
  { name: 'Beethoven, Ludwig van', life: '1770–1827', works: 722 },
  { name: 'Chopin, Frédéric', life: '1810–1849', works: 263 },
  { name: 'Debussy, Claude', life: '1862–1918', works: 214 },
  { name: 'Fauré, Gabriel', life: '1845–1924', works: 177 },
  { name: 'Field, John', life: '1782–1837', works: 92 },
  { name: 'Joplin, Scott', life: '1868–1917', works: 61 },
  { name: 'Satie, Erik', life: '1866–1925', works: 151 }
];

const KIND_LABEL = { score: 'Full score', parts: 'Parts', arr: 'Arrangements' };

const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const byId = id => WORKS.find(w => w.id === id);
const fileById = id => { for (const w of WORKS) for (const f of w.files) if (f.id === id) return { w, f }; };
const shortName = c => { const [last, first] = c.split(', '); return first ? `${first} ${last}` : last; };
const lastName = c => c.split(', ')[0];
const initials = c => { const [last, first] = c.split(', '); return (first ? first[0] : '') + last[0]; };
const fmtDl = n => n >= 1000 ? `${(n / 1000).toFixed(n >= 10000 ? 0 : 1)}k` : `${n}`;

function lic(l) {
  if (l === 'pd') return '<span class="lic pd"><i class="ti ti-circle-check"></i>Public domain</span>';
  if (l === 'cc') return '<span class="lic cc"><i class="ti ti-creative-commons"></i>CC BY</span>';
  return '<span class="lic nus" title="Still under copyright in the United States"><i class="ti ti-lock"></i>Not PD in US</span>';
}

function searchWorks(q) {
  q = q.trim().toLowerCase();
  if (!q) return [];
  const fold = s => s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');
  const tokens = fold(q).split(/\s+/);
  return WORKS.filter(w => {
    const hay = fold(`${w.title} ${w.composer} ${w.genre} ${w.cat} ${w.pieces.join(' ')}`);
    return tokens.every(t => hay.includes(t));
  });
}

// Wires every [data-check] button to toggle its own "on" class and calls back.
function wireToggles(root, cb) {
  root.addEventListener('click', e => {
    const t = e.target.closest('[data-toggle]');
    if (!t) return;
    t.classList.toggle('on');
    cb && cb(t);
  });
}
