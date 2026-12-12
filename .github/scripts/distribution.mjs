import { createPrivateKey, sign, X509Certificate } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';

const bundle = 'com.mylifer.homekitpass';
const { KEY_ID, ISSUER, TEAM } = process.env;
const [apiKey, signingKey, output] = process.argv.slice(2);
const encode = obj => Buffer.from(JSON.stringify(obj)).toString('base64url');
const now = Math.floor(Date.now() / 1000);
const claims = { iss: ISSUER, iat: now - 10, exp: now + 600, aud: 'appstoreconnect-v1' };
const message = encode({ alg: 'ES256', kid: KEY_ID, typ: 'JWT' }) + '.' + encode(claims);
const signature = sign('sha256', Buffer.from(message), {
  key: readFileSync(apiKey), dsaEncoding: 'ieee-p1363'
});
const token = message + '.' + signature.toString('base64url');

async function apple(path, data) {
  const response = await fetch('https://api.appstoreconnect.apple.com/v1/' + path, {
    method: data ? 'POST' : 'GET',
    redirect: 'error',
    headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
    body: data ? JSON.stringify({ data }) : undefined
  });
  const result = await response.json();
  if (!response.ok) {
    const codes = result.errors?.map(e => e.code + ' ' + e.title).join(', ');
    throw new Error(path.split('?')[0] + ' ' + response.status + ' ' + codes);
  }
  return result.data;
}

// Never issue or revoke team certificates during a build.
const key = createPrivateKey(readFileSync(signingKey));
const certs = await apple('certificates?filter[certificateType]=DISTRIBUTION&limit=200');
const match = certs.find(({ attributes }) => {
  const cert = new X509Certificate(Buffer.from(attributes.certificateContent, 'base64'));
  return cert.checkPrivateKey(key) && cert.subject.split('\n').includes('OU=' + TEAM)
    && Date.parse(cert.validTo) > Date.now();
});
if (!match) throw new Error('No active Apple Distribution certificate matches the signing key');
writeFileSync(output + '/distribution.cer', Buffer.from(match.attributes.certificateContent, 'base64'));

const name = 'HomeKitPass HomeKit ' + match.id;
const profiles = await apple('profiles?filter[name]=' + encodeURIComponent(name));
let profile = profiles.find(p => p.attributes.name === name &&
  p.attributes.profileType === 'IOS_APP_STORE' && p.attributes.profileState === 'ACTIVE');
if (!profile) {
  const ids = await apple('bundleIds?filter[identifier]=' + bundle);
  const id = ids.find(item => item.attributes.identifier === bundle);
  if (!id) throw new Error('Bundle ID missing');
  const capabilities = await apple('bundleIds/' + id.id + '/bundleIdCapabilities');
  if (!capabilities.some(c => c.attributes.capabilityType === 'HOMEKIT')) {
    await apple('bundleIdCapabilities', {
      type: 'bundleIdCapabilities',
      attributes: { capabilityType: 'HOMEKIT' },
      relationships: { bundleId: { data: { type: 'bundleIds', id: id.id } } }
    });
  }
  profile = await apple('profiles', {
    type: 'profiles', attributes: { name, profileType: 'IOS_APP_STORE' },
    relationships: {
      bundleId: { data: { type: 'bundleIds', id: id.id } },
      certificates: { data: [{ type: 'certificates', id: match.id }] }
    }
  });
}
writeFileSync(output + '/app.mobileprovision', Buffer.from(profile.attributes.profileContent, 'base64'));
