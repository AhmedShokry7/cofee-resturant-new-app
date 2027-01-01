import { open, seal } from "./vault.mjs";

function envelope(row) {
  return Buffer.concat([
    Buffer.from(row.credential_nonce, "base64"),
    Buffer.from(row.credential_tag, "base64"),
    Buffer.from(row.credential_ciphertext, "base64"),
  ]);
}

function rowFromEnvelope(row, bytes, version) {
  return {
    credential_key_version: version,
    credential_nonce: bytes.subarray(0, 12).toString("base64"),
    credential_tag: bytes.subarray(12, 28).toString("base64"),
    credential_ciphertext: bytes.subarray(28).toString("base64"),
  };
}

/** Rewraps one unit without changing the plaintext or its AAD identity. */
export function rewrapCredential(
  row,
  { unitId, environment, currentKey, targetKey, targetVersion },
) {
  const currentVersion = Number(row.credential_key_version ?? 1);
  if (
    !Number.isSafeInteger(currentVersion) || currentVersion < 1 ||
    !Number.isSafeInteger(targetVersion) || targetVersion < 1
  ) throw Error("invalid_key_version");
  const context = `zatca:${unitId}:${environment}`;
  if (currentVersion === targetVersion) {
    open(envelope(row), targetKey, context);
    return { ...row, state: "already_rotated" };
  }
  if (currentVersion > targetVersion) throw Error("rotation_version_regressed");
  const plaintext = open(envelope(row), currentKey, context);
  const wrapped = seal(plaintext, targetKey, context);
  return {
    state: "rotated",
    ...row,
    ...rowFromEnvelope(row, wrapped, targetVersion),
  };
}

