// Sends an app bundle to Google Play's internal testing track, and never to
// any other. Used by the Release workflow (docs/releasing.md).
//   node tool/google_play.mjs <file.aab> <version> <build number> <notes.md> [--try]
// --try does everything except the last step, so Play checks it and keeps
// nothing. Needs GOOGLE_PLAY_SERVICE_ACCOUNT: the service account's key (JSON).
import {createSign} from 'node:crypto';
import {readFileSync} from 'node:fs';

const [, , file, version, build, notesFile, flag] = process.argv;
const track = 'internal';
const host = 'https://androidpublisher.googleapis.com';
const app = 'androidpublisher/v3/applications/com.encoresheets.encoreSheets';
const account = JSON.parse(process.env.GOOGLE_PLAY_SERVICE_ACCOUNT);

/**
 * Play takes 500 characters of plain text: as many whole points as fit, up to
 * the first heading and without those about other devices.
 */
function shortNotes(markdown) {
  let text = '';
  for (const line of markdown.split('\n')) {
    const plain = line.trim().replace(/\*\*|`/g, '')
      .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1').replace(/^[-*] /, '• ');
    if (plain.startsWith('#')) break;
    if (!plain || /\b(Windows|Mac|iPad|iPhone|TestFlight)\b/.test(plain)) continue;
    const next = text ? `${text}\n${plain}` : plain;
    if ([...next].length <= 500) text = next;
  }
  return text || `Encore Sheets ${version}`;
}

async function call(method, url, {headers = {}, body} = {}) {
  const response = await fetch(url, {method, headers, body});
  const text = await response.text();
  if (!response.ok) {
    throw new Error(`${method} ${new URL(url).pathname}: ${response.status} ${text}`);
  }
  return text ? JSON.parse(text) : {};
}

async function signIn() {
  const part = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const claim = `${part({alg: 'RS256', typ: 'JWT'})}.${part({
    iss: account.client_email, aud: 'https://oauth2.googleapis.com/token',
    scope: 'https://www.googleapis.com/auth/androidpublisher',
    iat: now, exp: now + 3600})}`;
  const signature = createSign('RSA-SHA256').update(claim)
    .sign(account.private_key, 'base64url');
  const {access_token: token} = await call('POST',
    'https://oauth2.googleapis.com/token', {body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${claim}.${signature}`})});
  return token;
}

const Authorization = `Bearer ${await signIn()}`;
const send = (method, path, body) => call(method, `${host}/${app}/${path}`, {
  headers: {Authorization, 'Content-Type': 'application/json'},
  body: body && JSON.stringify(body)});

// Play changes nothing until the edit is committed.
const {id} = await send('POST', 'edits', {});
const edit = `edits/${id}`;
try {
  const {defaultLanguage} = await send('GET', `${edit}/details`);
  const {bundles = []} = await send('GET', `${edit}/bundles`);
  if (bundles.some((b) => String(b.versionCode) === build)) {
    console.log(`Play has build ${build} already`); // Run again after a failure.
  } else {
    const sent = await call('POST',
      `${host}/upload/${app}/${edit}/bundles?uploadType=media`, {
        headers: {Authorization, 'Content-Type': 'application/octet-stream'},
        body: readFileSync(file)});
    if (String(sent.versionCode) !== build) {
      throw new Error(`The bundle is build ${sent.versionCode}, not ${build}`);
    }
    console.log(`Sent build ${build}`);
  }
  await send('PUT', `${edit}/tracks/${track}`, {track, releases: [{
    name: version, versionCodes: [build], status: 'completed',
    releaseNotes: [{language: defaultLanguage,
      text: shortNotes(readFileSync(notesFile, 'utf8'))}]}]});
  await send('POST', `${edit}:validate`);
  if (flag === '--try') {
    await send('DELETE', edit);
    console.log('Play accepts it. Nothing was released.');
  } else {
    await send('POST', `${edit}:commit`);
    console.log(`${version} is on Google Play's ${track} testing track`);
  }
} catch (e) {
  await send('DELETE', edit).catch(() => {});
  throw e;
}
