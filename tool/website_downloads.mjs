// Points the website's downloads at the page of the newest GitHub release that
// has each file, just before the site is published (.github/workflows/website.yml):
// shows the buttons in index.html, fills in the version and adds the
// /download/ addresses to _redirects. GitHub keeps the files, as Cloudflare
// Pages takes none over 25 MB.
//   node tool/website_downloads.mjs
import {readFileSync, writeFileSync} from 'node:fs';

const files = {mac: '-mac.dmg', windows: '-windows-setup.exe', android: '-android.apk'};
const site = new URL('../website/', import.meta.url);
const token = process.env.GH_TOKEN;

const response = await fetch(
  'https://api.github.com/repos/zero-is-one/encore-sheets/releases?per_page=100',
  {headers: token ? {Authorization: `Bearer ${token}`} : {}});
if (!response.ok) throw new Error(`GitHub releases: ${response.status}`);

// v0.9.0-beta.6 as numbers; the final 0.9.0 comes after its betas.
const order = (tag) => {
  const m = /^v(\d+)\.(\d+)\.(\d+)(?:-beta\.(\d+))?$/.exec(tag);
  return m && [+m[1], +m[2], +m[3], m[4] ? +m[4] : Infinity];
};
const newestFirst = (a, b) => {
  const x = order(a.tag_name), y = order(b.tag_name);
  const i = x.findIndex((n, k) => n !== y[k]);
  return i < 0 ? 0 : y[i] > x[i] ? 1 : -1;
};
const releases = (await response.json())
  .filter((r) => !r.draft && order(r.tag_name)).sort(newestFirst);

const page = new URL('index.html', site);
let html = readFileSync(page, 'utf8');
let redirects = '';
for (const [name, ending] of Object.entries(files)) {
  const uploaded = (r) => r.assets.find(
    (a) => a.state === 'uploaded' && a.name.endsWith(ending));
  const release = releases.find(uploaded);
  if (!release) {
    console.log(`${name}: no release has one, so its button stays hidden`);
    continue;
  }
  const mark = ` data-download="${name}" hidden>`;
  if (!html.includes(mark)) throw new Error(`index.html has no ${name} download`);
  const version = release.tag_name.slice(1);
  html = html.split('\n').map((line) => line.includes(mark)
    ? line.replaceAll(mark, '>').replaceAll('{version}', version) : line).join('\n');
  const url = release.html_url;
  redirects += `/download/${name} ${url} 302\n`;
  console.log(`${name}: ${url}`);
}
writeFileSync(page, html);
const list = new URL('_redirects', site);
writeFileSync(list, `${readFileSync(list, 'utf8').trimEnd()}\n${redirects}`);
