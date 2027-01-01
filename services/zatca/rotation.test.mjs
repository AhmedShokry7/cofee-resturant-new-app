import test from "node:test";
import assert from "node:assert/strict";
import { randomBytes, randomUUID } from "node:crypto";
import { keyFrom, open, seal } from "./vault.mjs";
import { rewrapCredential } from "./rotation.mjs";

function persisted(bytes, version) {
  return {
    credential_key_version: version,
    credential_nonce: bytes.subarray(0, 12).toString("base64"),
    credential_tag: bytes.subarray(12, 28).toString("base64"),
    credential_ciphertext: bytes.subarray(28).toString("base64"),
  };
}

function encrypted(row) {
  return Buffer.concat([
    Buffer.from(row.credential_nonce, "base64"),
    Buffer.from(row.credential_tag, "base64"),
    Buffer.from(row.credential_ciphertext, "base64"),
  ]);
}

test("versioned wrapping-key rotation preserves credentials and resumes after commit", () => {
  const unitId = randomUUID();
  const environment = "simulation";
  const context = `zatca:${unitId}:${environment}`;
  const currentKey = keyFrom(randomBytes(32).toString("base64"));
  const targetKey = keyFrom(randomBytes(32).toString("base64"));
  const original = { privateKeyPem: "synthetic-private-key", credentials: { token: "synthetic-token" } };
  const row = persisted(seal(original, currentKey, context), 1);
  const rotated = rewrapCredential(row, {
    unitId,
    environment,
    currentKey,
    targetKey,
    targetVersion: 2,
  });
  assert.equal(rotated.state, "rotated");
  assert.equal(rotated.credential_key_version, 2);
  assert.deepEqual(open(encrypted(rotated), targetKey, context), original);
  assert.throws(() => open(encrypted(rotated), currentKey, context));

  const resumed = rewrapCredential(rotated, {
    unitId,
    environment,
    currentKey: targetKey,
    targetKey,
    targetVersion: 2,
  });
  assert.equal(resumed.state, "already_rotated");
  assert.deepEqual(open(encrypted(resumed), targetKey, context), original);
});
