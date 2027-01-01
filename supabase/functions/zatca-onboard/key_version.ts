type SecretReader = (name: string) => string | undefined;

export function activeWrapKeyVersion(
  environment: string,
  read: SecretReader,
): number {
  const normalized = environment.toUpperCase();
  if (!/^(SANDBOX|SIMULATION|PRODUCTION)$/.test(normalized)) {
    throw new Error("invalid_environment");
  }
  const value = read(`ZATCA_WRAP_KEY_ACTIVE_VERSION_${normalized}`) ?? "1";
  if (!/^[1-9][0-9]?$/.test(value)) {
    throw new Error("invalid_wrapping_key_version");
  }
  return Number(value);
}

export function wrappingKeyBytes(
  environment: string,
  version: number,
  read: SecretReader,
): Uint8Array {
  const normalized = environment.toUpperCase();
  if (
    !/^(SANDBOX|SIMULATION|PRODUCTION)$/.test(normalized) ||
    !Number.isSafeInteger(version) || version < 1 || version > 99
  ) throw new Error("invalid_wrapping_key_version");
  const encoded = read(`ZATCA_WRAP_KEY_${normalized}_V${version}`) ??
    (version === 1 ? read(`ZATCA_WRAP_KEY_${normalized}`) : undefined);
  if (!encoded) throw new Error("wrapping_key_unavailable");
  let key: Uint8Array;
  try {
    key = Uint8Array.from(
      atob(encoded),
      (character) => character.charCodeAt(0),
    );
  } catch {
    throw new Error("wrapping_key_unavailable");
  }
  if (key.length !== 32) throw new Error("wrapping_key_unavailable");
  return key;
}
