// Waits until Apple has processed a TestFlight build. An upload can succeed
// and still be rejected minutes later, with the reason sent only by email.
//   node tool/wait_for_testflight.mjs <build number>
// Needs API_KEY_ID, API_ISSUER_ID and the key file, as altool does.
import {sign} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {homedir} from 'node:os';

const bundleId = 'com.encoresheets.encoreSheets';
const minutes = 40;
const [, , build] = process.argv;
const {API_KEY_ID: keyId, API_ISSUER_ID: issuer} = process.env;
const key = readFileSync(
  `${homedir()}/.appstoreconnect/private_keys/AuthKey_${keyId}.p8`);

async function get(path) {
  const part = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const head = `${part({alg: 'ES256', kid: keyId, typ: 'JWT'})}.${part(
    {iss: issuer, iat: now, exp: now + 600, aud: 'appstoreconnect-v1'})}`;
  const signature = sign('sha256', Buffer.from(head),
    {key, dsaEncoding: 'ieee-p1363'}).toString('base64url');
  const response = await fetch(`https://api.appstoreconnect.apple.com/v1/${path}`,
    {headers: {Authorization: `Bearer ${head}.${signature}`}});
  if (!response.ok) throw new Error(`App Store Connect: ${response.status}`);
  return (await response.json()).data;
}

let last;
for (let i = 0; i < minutes * 2; i++) {
  try {
    const [app] = await get(`apps?filter[bundleId]=${bundleId}`);
    const [found] = await get(`builds?filter[app]=${app.id}&filter[version]=${build}`);
    const state = found?.attributes.processingState ?? 'not listed yet';
    if (state !== last) console.log(`Build ${build}: ${state}`);
    last = state;
    if (state === 'VALID') process.exit(0);
    if (state === 'INVALID' || state === 'FAILED') break;
  } catch (e) {
    console.log(String(e)); // Try again: a hiccup shouldn't fail the build.
  }
  await new Promise((done) => setTimeout(done, 30000));
}
console.log(`::error::Apple has not accepted build ${build}. ` +
  'It emails the reason to the App Store Connect account.');
process.exit(1);
