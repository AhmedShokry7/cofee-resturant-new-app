import type { AgentMessage, AgentTool, ToolModelReply } from "./admin-agent.ts";

export const WRITE_DISCOVERY_TOOL_NAME = "select_write_capabilities";

/** The same planner prompt/schema is used by the runtime and live probe. */
export function buildWriteDiscoveryRequest(
  messages: AgentMessage[],
  candidates: AgentTool[],
) {
  const names = candidates.map((tool) => tool.name);
  return {
    messages: [
      {
        role: "system" as const,
        content:
          `Select the reviewed write-preview capabilities needed for the user's current objective. Selection does not execute a business action. Return an empty names array for a read-only request or when a write is ambiguous. Include all relevant previews for a multi-step objective. Available previews (name, purpose, permission): ${
            JSON.stringify(candidates.map((tool) => ({
              name: tool.name,
              purpose: tool.description,
              permission: tool.permission,
            })))
          }`,
      },
      ...messages.filter((message) =>
        message.role === "user" || message.role === "assistant"
      ).slice(-8),
    ],
    tools: [{
      name: WRITE_DISCOVERY_TOOL_NAME,
      description: "Choose reviewed write-preview tools for this objective.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: {
          names: {
            type: "array",
            maxItems: 16,
            items: { type: "string", enum: names },
          },
        },
        required: ["names"],
      },
    }],
  };
}

export function parseWriteDiscoveryReply(
  reply: ToolModelReply,
  candidates: AgentTool[],
): string[] {
  if (
    reply.calls?.length !== 1 ||
    reply.calls[0].name !== WRITE_DISCOVERY_TOOL_NAME
  ) {
    throw new Error("capability_selection_missing");
  }
  let args: unknown;
  try {
    args = JSON.parse(reply.calls[0].arguments);
  } catch {
    throw new Error("invalid_capability_selection");
  }
  const names = args && typeof args === "object"
    ? (args as Record<string, unknown>).names
    : undefined;
  const allowed = new Set(candidates.map((tool) => tool.name));
  if (
    !Array.isArray(names) || names.length > 16 ||
    names.some((name) => typeof name !== "string" || !allowed.has(name))
  ) {
    throw new Error("invalid_capability_selection");
  }
  return [...new Set(names)];
}
