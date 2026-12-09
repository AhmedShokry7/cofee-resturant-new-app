export function reconciliationKey(
  readEnv: (name: string) => string | undefined = (name) => Deno.env.get(name),
): string {
  const key = readEnv("MOYASAR_RECONCILIATION_KEY");
  if (!key?.startsWith("sk_live_")) {
    throw new Error("provider_live_key_unavailable");
  }
  return key;
}
