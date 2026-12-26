import { sign } from 'node:crypto';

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
  if (!response.ok) throw Error("Apple HTTP " + response.status);
  return result.data;
}

// Only record the failure class and stack symbols. Never print reports, comments or tester data.
const builds = await apple('builds?filter[app]=' + app + '&filter[version]=' + BUILD_NUMBER +
  '&filter[preReleaseVersion.version]=1.0&filter[preReleaseVersion.platform]=IOS');
if (builds.length !== 1) throw Error('No unique iOS build');
const submissions = await apple('apps/' + app + '/betaFeedbackCrashSubmissions?filter[build]=' +
  encodeURIComponent(builds[0].id) + '&limit=5&sort=-createdDate');
console.log('Crash submissions (max 5):', submissions.length);
for (const submission of submissions) {
  const log = (await apple('betaFeedbackCrashSubmissions/' + encodeURIComponent(submission.id) + '/crashLog'))?.attributes?.logText ?? '';
  const clean = s => String(s ?? '').replace(/[^A-Za-z0-9_ .:+$()\-]/g, '').slice(0,140);
  if (log.trim().startsWith('{')) {
    let d;
    try { d = JSON.parse(log); } catch {
      try { d = JSON.parse(log.slice(log.indexOf('\n')+1)); } catch { console.log('Unknown JSON'); continue; }
    }
    console.log('Exception',clean(d.exception?.type),clean(d.termination?.namespace),clean(d.termination?.code));
    for (const f of (d.lastExceptionBacktrace ?? d.threads?.find(t=>t.triggered)?.frames ?? []).slice(0,22))
      console.log('Frame',clean(d.usedImages?.[f.imageIndex]?.name),clean(f.symbol),Number(f.imageOffset));
  } else {
    for (const key of ['Exception Type','Termination Reason','Triggered by Thread'])
      console.log(key,clean(log.match(new RegExp('^'+key+': +(.+)$','m'))?.[1]));
    const trace = log.split(/(?:Last Exception Backtrace|Thread \d+ Crashed[^:\n]*):\s*\n/)[1] ?? '';
    for (const line of trace.split('\n').slice(0,22)) {
      if (!/^\d+\s+\S+\s+0x/i.test(line)) break;
      console.log('Frame',clean(line));
    }
  }
}
