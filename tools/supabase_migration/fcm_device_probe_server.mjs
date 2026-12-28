// One-shot local FCM device probe. The device token stays in memory and is
// never written to disk or printed. Bind only to loopback; use adb reverse.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import http from 'node:http';

const project = 'new-coffee-zurich';
const port = Number(process.env.FCM_PROBE_PORT || 18765);
const serviceAccountPath = path.join(
  os.homedir(),
  '.supabase-migration-config',
  'zurich-firebase-service-account.json',
);
const account = JSON.parse(fs.readFileSync(serviceAccountPath, 'utf8'));
if (account.project_id !== project || account.type !== 'service_account') {
  throw new Error('Firebase probe service account does not match Zurich.');
}

function base64url(value) {
  return Buffer.from(value).toString('base64url');
}

async function accessToken() {
  const now = Math.floor(Date.now() / 1000);
  const unsigned = `${base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))}.${base64url(JSON.stringify({
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  }))}`;
  const signer = crypto.createSign('RSA-SHA256');
  signer.update(unsigned);
  const assertion = `${unsigned}.${signer.sign(account.private_key).toString('base64url')}`;
  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
    signal: AbortSignal.timeout(15000),
  });
  if (!response.ok) throw new Error(`Firebase OAuth returned ${response.status}.`);
  return (await response.json()).access_token;
}

let consumed = false;
const server = http.createServer(async (request, response) => {
  if (request.method !== 'POST' || request.url !== '/send' || consumed) {
    response.writeHead(404).end();
    return;
  }
  consumed = true;
  try {
    let body = '';
    for await (const chunk of request) {
      body += chunk;
      if (body.length > 4096) throw new Error('Probe payload too large.');
    }
    const token = JSON.parse(body).token;
    if (typeof token !== 'string' || token.length < 100 || token.length > 4096) {
      throw new Error('Device token shape invalid.');
    }
    const bearer = await accessToken();
    const sent = await fetch(
      `https://fcm.googleapis.com/v1/projects/${project}/messages:send`,
      {
        method: 'POST',
        headers: {
          authorization: `Bearer ${bearer}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token,
            notification: {
              title: 'Zurich Firebase verification',
              body: 'FCM delivery check completed.',
            },
            data: { probe: 'zurich-fcm-delivery' },
            android: { priority: 'HIGH' },
          },
        }),
        signal: AbortSignal.timeout(20000),
      },
    );
    response.writeHead(sent.ok ? 200 : 502, { 'content-type': 'application/json' });
    response.end(JSON.stringify({ accepted: sent.ok }));
    console.log(JSON.stringify({
      status: sent.ok ? 'fcm_provider_accepted_device_message' : 'fcm_provider_rejected_device_message',
      http: sent.status,
      tokenPrinted: false,
      oauthCredentialPrinted: false,
    }));
  } catch (error) {
    response.writeHead(502, { 'content-type': 'application/json' });
    response.end(JSON.stringify({ accepted: false }));
    console.log(JSON.stringify({
      status: 'fcm_device_probe_failed',
      reason: String(error?.message || 'failure').replace(/[^A-Za-z0-9 ._-]/g, '').slice(0, 80),
      tokenPrinted: false,
    }));
  } finally {
    server.close();
  }
});
server.listen(port, '127.0.0.1', () => {
  console.log(JSON.stringify({ status: 'fcm_device_probe_ready', port, host: 'loopback' }));
});
