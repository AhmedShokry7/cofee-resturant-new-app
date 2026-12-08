#!/usr/bin/env node
// Safe, dependency-free HTTP read load runner. It deliberately accepts loopback only.
import { setTimeout as delay } from 'node:timers/promises';
import { performance } from 'node:perf_hooks';
import os from 'node:os';

function option(name, fallback) {
  const at = process.argv.indexOf(`--${name}`);
  return at < 0 ? fallback : process.argv[at + 1];
}
const target = option('url', 'http://127.0.0.1:8080/health');
const users = Number(option('users', '10'));
const seconds = Number(option('seconds', '10'));
const thinkMs = Number(option('think-ms', '100'));
const maxUsers = Number(option('max-users', '100'));
const parsed = new URL(target);
if (!['127.0.0.1', 'localhost', '[::1]'].includes(parsed.hostname) || !['http:', 'https:'].includes(parsed.protocol)) {
  throw new Error('Safety stop: load target must be an HTTP(S) loopback URL.');
}
if (![users, seconds, thinkMs, maxUsers].every(Number.isFinite) || users < 1 || users > maxUsers || seconds < 1 || seconds > 3600 || thinkMs < 0 || maxUsers > 10000) {
  throw new Error('Invalid limits: users must be 1..max-users, duration 1..3600s, max-users <= 10000.');
}
const stopAt = performance.now() + seconds * 1000;
const startedAt = performance.now();
const samples = [];
let ok = 0, errors = 0, bytes = 0;
async function worker() {
  while (performance.now() < stopAt) {
    const start = performance.now();
    try {
      const response = await fetch(target, { signal: AbortSignal.timeout(10000), headers: { 'user-agent': 'new-coffee-local-load/1.0' } });
      const body = await response.arrayBuffer();
      bytes += body.byteLength;
      samples.push(performance.now() - start);
      if (response.status >= 200 && response.status < 400) ok++;
      else errors++;
    } catch { samples.push(performance.now() - start); errors++; }
    if (thinkMs) await delay(thinkMs);
  }
}
await Promise.all(Array.from({ length: users }, worker));
samples.sort((a, b) => a - b);
const percentile = p => samples.length ? Math.round(samples[Math.min(samples.length - 1, Math.ceil(p * samples.length) - 1)] * 100) / 100 : null;
const elapsedSeconds = (performance.now() - startedAt) / 1000;
console.log(JSON.stringify({ target, users, duration_seconds: elapsedSeconds, requests: ok + errors, successful: ok, errors, error_rate: (ok + errors) ? errors / (ok + errors) : 0, requests_per_second: Math.round((ok + errors) / elapsedSeconds * 100) / 100, latency_ms: { p50: percentile(.5), p95: percentile(.95), p99: percentile(.99) }, response_bytes: bytes, client: { platform: process.platform, cpus: os.cpus().length } }, null, 2));
if (errors) process.exitCode = 1;
