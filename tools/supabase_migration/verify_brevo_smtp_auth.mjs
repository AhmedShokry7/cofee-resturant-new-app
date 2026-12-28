// No-message SMTP AUTH check. Reads credentials from private local config and
// never prints username or password. Uses STARTTLS and a bounded timeout.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import net from 'node:net';
import tls from 'node:tls';

const configPath = path.join(
  os.homedir(),
  '.supabase-migration-config',
  'zurich-destination.env',
);
function readEnv(file) {
  const values = new Map();
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    if (!line || /^\s*#/.test(line)) continue;
    const index = line.indexOf('=');
    if (index > 0) values.set(line.slice(0, index).trim(), line.slice(index + 1));
  }
  return values;
}
const env = readEnv(configPath);
const host = env.get('AUTH_SMTP_HOST');
const user = env.get('AUTH_SMTP_USER');
const pass = env.get('AUTH_SMTP_PASS');
if (host !== 'smtp-relay.brevo.com' || !user || !pass || /^__.*__$/.test(pass)) {
  throw new Error('Private Zurich SMTP settings are incomplete.');
}
const port = Number(env.get('AUTH_SMTP_PORT'));
if (!Number.isInteger(port) || port !== 587) throw new Error('Unexpected SMTP port.');

function reader(socket) {
  let buffer = '';
  let lines = [];
  let waiting = null;
  const onData = (chunk) => {
    buffer += chunk.toString('utf8');
    for (;;) {
      const end = buffer.indexOf('\r\n');
      if (end < 0) break;
      const line = buffer.slice(0, end);
      buffer = buffer.slice(end + 2);
      lines.push(line);
      if (/^\d{3} /.test(line)) {
        const reply = lines.join('\n');
        lines = [];
        if (waiting) {
          const resolve = waiting;
          waiting = null;
          resolve(reply);
        }
      }
    }
  };
  socket.on('data', onData);
  return {
    next() {
      if (waiting) throw new Error('Concurrent SMTP reply read.');
      return new Promise((resolve, reject) => {
        const timer = setTimeout(() => {
          waiting = null;
          reject(new Error('SMTP reply timeout.'));
        }, 10000);
        waiting = (reply) => {
          clearTimeout(timer);
          resolve(reply);
        };
      });
    },
    detach() { socket.removeListener('data', onData); },
  };
}
function code(reply) { return Number(reply.slice(0, 3)); }
function expect(reply, allowed, step) {
  if (!allowed.includes(code(reply))) throw new Error(`SMTP ${step} returned ${code(reply)}.`);
}

let socket;
try {
  socket = net.connect({ host, port });
  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('SMTP connect timeout.')), 10000);
    socket.once('connect', () => { clearTimeout(timer); resolve(); });
    socket.once('error', reject);
  });
  let read = reader(socket);
  expect(await read.next(), [220], 'greeting');
  socket.write('EHLO zurich-migration-check.invalid\r\n');
  expect(await read.next(), [250], 'EHLO');
  socket.write('STARTTLS\r\n');
  expect(await read.next(), [220], 'STARTTLS');
  read.detach();
  const encrypted = tls.connect({ socket, servername: host, minVersion: 'TLSv1.2' });
  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('SMTP TLS timeout.')), 10000);
    encrypted.once('secureConnect', () => { clearTimeout(timer); resolve(); });
    encrypted.once('error', reject);
  });
  socket = encrypted;
  read = reader(socket);
  socket.write('EHLO zurich-migration-check.invalid\r\n');
  expect(await read.next(), [250], 'TLS EHLO');
  const token = Buffer.from(`\0${user}\0${pass}`, 'utf8').toString('base64');
  socket.write(`AUTH PLAIN ${token}\r\n`);
  const auth = await read.next();
  expect(auth, [235], 'AUTH');
  socket.write('QUIT\r\n');
  await read.next();
  console.log(JSON.stringify({ status: 'smtp_auth_passed', tls: true, message_sent: false }));
} catch (error) {
  console.log(JSON.stringify({
    status: 'smtp_auth_failed',
    reason: String(error?.message || 'SMTP error').replace(/[^A-Za-z0-9 ._-]/g, '').slice(0, 80),
    credentials_printed: false,
    message_sent: false,
  }));
  process.exitCode = 1;
} finally {
  socket?.destroy();
}
