/** Shared contracts for reviewed business capabilities exposed to an agent. */
export type CapabilityRisk = "read_only" | "write_preview";

export type BusinessCapability<
  Context extends Record<string, unknown> = Record<string, unknown>,
> = {
  name: string;
  description: string;
  parameters: Record<string, unknown>;
  permission: string;
  /** Extra server-checked permissions required in addition to `permission`. */
  additionalPermissions?: string[];
  risk: CapabilityRisk;
  rpc: string;
  args: (input: Record<string, unknown>) => Record<string, unknown>;
  /** Strip or bound RPC output before it reaches the model or task context. */
  normalizeResult?: (result: unknown) => unknown;
  domain?: string;
  contextKey?: string;
  /** A compact evidence key made available after a successful execution. */
  evidenceKey?: string;
  /** Bilingual terms used only to narrow which schemas the model sees. */
  intentKeywords?: string[];
  requiresContext?: string;
  /** Additional verified result keys needed before this capability is offered. */
  requiresContexts?: string[];
  /** Argument fields that must resolve against prior authorized tool output. */
  entityReferences?: Record<string, {
    entity: string;
    contextKey: string;
    rowsPath?: string;
    idField: string;
    labelFields: string[];
    many?: boolean;
  }>;
  beforeExecute?: (
    input: Record<string, unknown>,
    context: Context,
  ) => string | undefined;
  prepareInput?: (
    input: Record<string, unknown>,
    context: Context,
  ) => Record<string, unknown>;
  makeConfirmation?: (
    result: unknown,
    input: Record<string, unknown>,
    executionInput: Record<string, unknown>,
    context: Context,
  ) => Record<string, unknown>;
};

export type CapabilityRegistry<
  T extends BusinessCapability = BusinessCapability,
> = {
  all(): readonly T[];
  find(name: string): T | undefined;
  discover(
    filter?: { domain?: string; risk?: CapabilityRisk; permission?: string },
  ): T[];
};

/** Construct an immutable, validated registry. Discovery is metadata driven. */
export function createCapabilityRegistry<T extends BusinessCapability>(
  capabilities: readonly T[],
): CapabilityRegistry<T> {
  const entries = capabilities.map((capability) => ({
    ...capability,
    domain: capability.domain ?? capability.permission.split(".")[0],
  })) as T[];
  const names = new Set<string>();
  for (const capability of entries) {
    if (!/^[a-z][a-z0-9_]{1,63}$/.test(capability.name)) {
      throw new Error("invalid_capability_name");
    }
    if (names.has(capability.name)) {
      throw new Error("duplicate_capability_name");
    }
    names.add(capability.name);
    if (!capability.permission || !capability.rpc || !capability.description) {
      throw new Error("incomplete_capability_definition");
    }
  }
  return Object.freeze({
    all: () => entries,
    find: (name: string) => entries.find((item) => item.name === name),
    discover: (filter = {}) =>
      entries.filter((item) =>
        (filter.domain === undefined || item.domain === filter.domain) &&
        (filter.risk === undefined || item.risk === filter.risk) &&
        (filter.permission === undefined ||
          item.permission === filter.permission)
      ),
  });
}
