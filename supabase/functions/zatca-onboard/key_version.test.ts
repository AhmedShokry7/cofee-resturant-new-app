import { activeWrapKeyVersion, wrappingKeyBytes } from "./key_version.ts";

Deno.test("wrapping key versions select environment-specific keys", () => {
  const values: Record<string, string> = {
    ZATCA_WRAP_KEY_ACTIVE_VERSION_SIMULATION: "2",
    ZATCA_WRAP_KEY_SIMULATION_V1: btoa("a".repeat(32)),
    ZATCA_WRAP_KEY_SIMULATION_V2: btoa("b".repeat(32)),
    ZATCA_WRAP_KEY_SANDBOX_V1: btoa("c".repeat(32)),
  };
  const read = (name: string) => values[name];
  if (activeWrapKeyVersion("simulation", read) !== 2) {
    throw new Error("active version mismatch");
  }
  const simulation = wrappingKeyBytes("simulation", 2, read);
  if (simulation[0] !== "b".charCodeAt(0)) {
    throw new Error("versioned key mismatch");
  }
  const sandbox = wrappingKeyBytes("sandbox", 1, read);
  if (sandbox[0] !== "c".charCodeAt(0)) {
    throw new Error("environment key mismatch");
  }
});

Deno.test("legacy v1 key remains readable and unavailable rotations fail closed", () => {
  const legacy = btoa("a".repeat(32));
  const read = (name: string) =>
    name === "ZATCA_WRAP_KEY_SIMULATION" ? legacy : undefined;
  if (wrappingKeyBytes("simulation", 1, read)[0] !== "a".charCodeAt(0)) {
    throw new Error("legacy v1 key mismatch");
  }
  let blocked = false;
  try {
    wrappingKeyBytes("simulation", 2, read);
  } catch (error) {
    blocked = error instanceof Error &&
      error.message === "wrapping_key_unavailable";
  }
  if (!blocked) throw new Error("missing v2 key was not blocked");
});
