import { createCipheriv, createDecipheriv, randomBytes } from "node:crypto";

export function keyFrom(value) {
  const key = Buffer.from(value, "base64");
  if (key.length !== 32) throw Error("Invalid wrapping key");
  return key;
}
export function environmentKey(environment, version, source = process.env) {
  const normalized = String(environment).toUpperCase();
  if (!/^(SANDBOX|SIMULATION|PRODUCTION)$/.test(normalized)) {
    throw Error("Invalid key environment");
  }
  if (!Number.isSafeInteger(version) || version < 1 || version > 99) {
    throw Error("Invalid key version");
  }
  const versioned = source[`ZATCA_WRAP_KEY_${normalized}_V${version}`];
  const legacy = version === 1
    ? source[`ZATCA_WRAP_KEY_${normalized}`]
    : undefined;
  const value = versioned ?? legacy;
  if (typeof value !== "string" || value.length === 0) {
    throw Error("Wrapping key unavailable");
  }
  return keyFrom(value);
}

export function activeKeyVersion(environment, source = process.env) {
  const normalized = String(environment).toUpperCase();
  if (!/^(SANDBOX|SIMULATION|PRODUCTION)$/.test(normalized)) {
    throw Error("Invalid key environment");
  }
  const value = source[`ZATCA_WRAP_KEY_ACTIVE_VERSION_${normalized}`] ?? "1";
  if (!/^[1-9][0-9]?$/.test(value)) throw Error("Invalid active key version");
  return Number(value);
}
export function seal(unit, key, context = "") {
  const iv = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", key, iv);
  cipher.setAAD(Buffer.from(context, "utf8"));
  const body = Buffer.concat([
    cipher.update(JSON.stringify(unit), "utf8"),
    cipher.final(),
  ]);
  return Buffer.concat([iv, cipher.getAuthTag(), body]);
}
export function open(bytes, key, context = "") {
  const decipher = createDecipheriv("aes-256-gcm", key, bytes.subarray(0, 12));
  decipher.setAAD(Buffer.from(context, "utf8"));
  decipher.setAuthTag(bytes.subarray(12, 28));
  const body = Buffer.concat([
    decipher.update(bytes.subarray(28)),
    decipher.final(),
  ]);
  return JSON.parse(body.toString("utf8"));
}
