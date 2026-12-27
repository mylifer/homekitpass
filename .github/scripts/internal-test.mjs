import { sign } from 'node:crypto';
import { setTimeout as delay } from 'node:timers/promises';

const { KEY_ID, ISSUER, PRIVATE_KEY, BUILD_NUMBER } = process.env;
if (!/^[1-9][0-9]*$/.test(BUILD_NUMBER ?? '')) throw Error('Invalid build number');
const app = '6846425888';
const encode = obj => Buffer.from(JSON.stringify(obj)).toString('base64url');

async function apple(path, method = 'GET', data) {
  const now = Math.floor(Date.now() / 1000);
  const message = encode({ alg: 'ES256', kid: KEY_ID, typ: 'JWT' }) + '.' +
    encode({ iss: ISSUER, iat: now - 10, exp: now + 300, aud: 'appstoreconnect-v1' });
  const signature = sign('sha256', Buffer.from(message), {
    key: PRIVATE_KEY, dsaEncoding: 'ieee-p1363'
  });
  const token = message + '.' + signature.toString('base64url');
  const response = await fetch('https://api.appstoreconnect.apple.com/v1/' + path, {
    method, redirect: 'error', signal: AbortSignal.timeout(30000),
    headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
    body: data ? JSON.stringify({ data }) : undefined
  });
  if (response.status === 204) return;
  const result = await response.json();
  if (!response.ok) throw Error(path + ' ' + response.status + ' ' +
    result.errors?.map(e => e.code + ' ' + e.title).join(', '));
  return result.data;
}

// TestFlight shows this name. A refusal, such as a taken name, must not hold back the build.
if (process.env.APP_NAME) {
  try {
    for (const info of await apple('apps/' + app + '/appInfos')) {
      for (const { id, attributes } of await apple('appInfos/' + info.id + '/appInfoLocalizations')) {
        if (attributes.name === process.env.APP_NAME) continue;
        await apple('appInfoLocalizations/' + id, 'PATCH', {
          type: 'appInfoLocalizations', id, attributes: { name: process.env.APP_NAME }
        });
        console.log('NAME', attributes.locale, attributes.name, '->', process.env.APP_NAME);
      }
    }
  } catch (error) { console.log('NAME error', error.message); }
}

const groups = (await apple('apps/' + app + '/betaGroups?limit=200')).filter(g =>
  g.attributes.isInternalGroup && g.attributes.name === 'HomeKitPass Internal');
if (groups.length !== 1) throw Error('Internal group not uniquely identified');
const group = groups[0].id;
const query = 'builds?filter[app]=' + app + '&filter[version]=' + BUILD_NUMBER +
  '&filter[preReleaseVersion.version]=1.0&filter[preReleaseVersion.platform]=IOS';
let assigned = false;
for (let attempt = 0; attempt < 70; attempt++) {
  if (attempt) await delay(15000);
  const builds = await apple(query);
  if (builds.length > 1) throw Error('Ambiguous build');
  const build = builds[0];
  if (!build || build.attributes.processingState === 'PROCESSING') {
    console.log('Awaiting Apple processing');
    continue;
  }
  const { id, attributes } = build;
  if (attributes.processingState !== 'VALID' || attributes.expired) throw Error('Invalid or expired build');
  if (attributes.usesNonExemptEncryption === true) throw Error('Review encryption declaration');
  if (attributes.usesNonExemptEncryption == null) {
    await apple('builds/' + id, 'PATCH', { type: 'builds', id, attributes: { usesNonExemptEncryption: false } });
    continue;
  }
  const path = 'betaGroups/' + group + '/relationships/builds';
  const linked = (await apple(path + '?limit=200')).some(b => b.id === id);
  const detail = await apple('builds/' + id + '/buildBetaDetail');
  const state = detail.attributes.internalBuildState;
  console.log('iOS 1.0 (' + BUILD_NUMBER + ') HomeKitPass Internal', { linked, state });
  if (linked && state === 'IN_BETA_TESTING') process.exit(0);
  if (!linked && !assigned && ['READY_FOR_BETA_TESTING', 'IN_BETA_TESTING'].includes(state)) {
    await apple(path, 'POST', [{ type: 'builds', id }]);
    assigned = true;
  }
}
throw Error('Testing status not confirmed');
