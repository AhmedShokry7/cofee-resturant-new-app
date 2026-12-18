export const WRITE_DISCOVERY_TOOL_NAME = "select_write_capabilities";
/** The same planner prompt/schema is used by the runtime and live probe. */ export function buildWriteDiscoveryRequest(messages, candidates) {
  const names = candidates.map((tool)=>tool.name);
  return {
    messages: [
      {
        role: "system",
        content: `Select the reviewed write-preview capabilities needed for the user's current objective. Selection does not execute a business action. Return an empty names array for a read-only request or when a write is ambiguous. Include all relevant previews for a multi-step objective. Available previews (name, purpose, permission): ${JSON.stringify(candidates.map((tool)=>({
            name: tool.name,
            purpose: tool.description,
            permission: tool.permission
          })))}`
      },
      ...messages.filter((message)=>message.role === "user" || message.role === "assistant").slice(-8)
    ],
    tools: [
      {
        name: WRITE_DISCOVERY_TOOL_NAME,
        description: "Choose reviewed write-preview tools for this objective.",
        parameters: {
          type: "object",
          additionalProperties: false,
          properties: {
            names: {
              type: "array",
              maxItems: 16,
              items: {
                type: "string",
                enum: names
              }
            }
          },
          required: [
            "names"
          ]
        }
      }
    ]
  };
}
export function parseWriteDiscoveryReply(reply, candidates) {
  if (reply.calls?.length !== 1 || reply.calls[0].name !== WRITE_DISCOVERY_TOOL_NAME) {
    throw new Error("capability_selection_missing");
  }
  let args;
  try {
    args = JSON.parse(reply.calls[0].arguments);
  } catch  {
    throw new Error("invalid_capability_selection");
  }
  const names = args && typeof args === "object" ? args.names : undefined;
  const allowed = new Set(candidates.map((tool)=>tool.name));
  if (!Array.isArray(names) || names.length > 16 || names.some((name)=>typeof name !== "string" || !allowed.has(name))) {
    throw new Error("invalid_capability_selection");
  }
  return [
    ...new Set(names)
  ];
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvY2FwYWJpbGl0eS1kaXNjb3ZlcnkudHMiXSwic291cmNlc0NvbnRlbnQiOlsiaW1wb3J0IHR5cGUgeyBBZ2VudE1lc3NhZ2UsIEFnZW50VG9vbCwgVG9vbE1vZGVsUmVwbHkgfSBmcm9tIFwiLi9hZG1pbi1hZ2VudC50c1wiO1xuXG5leHBvcnQgY29uc3QgV1JJVEVfRElTQ09WRVJZX1RPT0xfTkFNRSA9IFwic2VsZWN0X3dyaXRlX2NhcGFiaWxpdGllc1wiO1xuXG4vKiogVGhlIHNhbWUgcGxhbm5lciBwcm9tcHQvc2NoZW1hIGlzIHVzZWQgYnkgdGhlIHJ1bnRpbWUgYW5kIGxpdmUgcHJvYmUuICovXG5leHBvcnQgZnVuY3Rpb24gYnVpbGRXcml0ZURpc2NvdmVyeVJlcXVlc3QoXG4gIG1lc3NhZ2VzOiBBZ2VudE1lc3NhZ2VbXSxcbiAgY2FuZGlkYXRlczogQWdlbnRUb29sW10sXG4pIHtcbiAgY29uc3QgbmFtZXMgPSBjYW5kaWRhdGVzLm1hcCgodG9vbCkgPT4gdG9vbC5uYW1lKTtcbiAgcmV0dXJuIHtcbiAgICBtZXNzYWdlczogW1xuICAgICAge1xuICAgICAgICByb2xlOiBcInN5c3RlbVwiIGFzIGNvbnN0LFxuICAgICAgICBjb250ZW50OlxuICAgICAgICAgIGBTZWxlY3QgdGhlIHJldmlld2VkIHdyaXRlLXByZXZpZXcgY2FwYWJpbGl0aWVzIG5lZWRlZCBmb3IgdGhlIHVzZXIncyBjdXJyZW50IG9iamVjdGl2ZS4gU2VsZWN0aW9uIGRvZXMgbm90IGV4ZWN1dGUgYSBidXNpbmVzcyBhY3Rpb24uIFJldHVybiBhbiBlbXB0eSBuYW1lcyBhcnJheSBmb3IgYSByZWFkLW9ubHkgcmVxdWVzdCBvciB3aGVuIGEgd3JpdGUgaXMgYW1iaWd1b3VzLiBJbmNsdWRlIGFsbCByZWxldmFudCBwcmV2aWV3cyBmb3IgYSBtdWx0aS1zdGVwIG9iamVjdGl2ZS4gQXZhaWxhYmxlIHByZXZpZXdzIChuYW1lLCBwdXJwb3NlLCBwZXJtaXNzaW9uKTogJHtcbiAgICAgICAgICAgIEpTT04uc3RyaW5naWZ5KGNhbmRpZGF0ZXMubWFwKCh0b29sKSA9PiAoe1xuICAgICAgICAgICAgICBuYW1lOiB0b29sLm5hbWUsXG4gICAgICAgICAgICAgIHB1cnBvc2U6IHRvb2wuZGVzY3JpcHRpb24sXG4gICAgICAgICAgICAgIHBlcm1pc3Npb246IHRvb2wucGVybWlzc2lvbixcbiAgICAgICAgICAgIH0pKSlcbiAgICAgICAgICB9YCxcbiAgICAgIH0sXG4gICAgICAuLi5tZXNzYWdlcy5maWx0ZXIoKG1lc3NhZ2UpID0+XG4gICAgICAgIG1lc3NhZ2Uucm9sZSA9PT0gXCJ1c2VyXCIgfHwgbWVzc2FnZS5yb2xlID09PSBcImFzc2lzdGFudFwiXG4gICAgICApLnNsaWNlKC04KSxcbiAgICBdLFxuICAgIHRvb2xzOiBbe1xuICAgICAgbmFtZTogV1JJVEVfRElTQ09WRVJZX1RPT0xfTkFNRSxcbiAgICAgIGRlc2NyaXB0aW9uOiBcIkNob29zZSByZXZpZXdlZCB3cml0ZS1wcmV2aWV3IHRvb2xzIGZvciB0aGlzIG9iamVjdGl2ZS5cIixcbiAgICAgIHBhcmFtZXRlcnM6IHtcbiAgICAgICAgdHlwZTogXCJvYmplY3RcIixcbiAgICAgICAgYWRkaXRpb25hbFByb3BlcnRpZXM6IGZhbHNlLFxuICAgICAgICBwcm9wZXJ0aWVzOiB7XG4gICAgICAgICAgbmFtZXM6IHtcbiAgICAgICAgICAgIHR5cGU6IFwiYXJyYXlcIixcbiAgICAgICAgICAgIG1heEl0ZW1zOiAxNixcbiAgICAgICAgICAgIGl0ZW1zOiB7IHR5cGU6IFwic3RyaW5nXCIsIGVudW06IG5hbWVzIH0sXG4gICAgICAgICAgfSxcbiAgICAgICAgfSxcbiAgICAgICAgcmVxdWlyZWQ6IFtcIm5hbWVzXCJdLFxuICAgICAgfSxcbiAgICB9XSxcbiAgfTtcbn1cblxuZXhwb3J0IGZ1bmN0aW9uIHBhcnNlV3JpdGVEaXNjb3ZlcnlSZXBseShcbiAgcmVwbHk6IFRvb2xNb2RlbFJlcGx5LFxuICBjYW5kaWRhdGVzOiBBZ2VudFRvb2xbXSxcbik6IHN0cmluZ1tdIHtcbiAgaWYgKFxuICAgIHJlcGx5LmNhbGxzPy5sZW5ndGggIT09IDEgfHxcbiAgICByZXBseS5jYWxsc1swXS5uYW1lICE9PSBXUklURV9ESVNDT1ZFUllfVE9PTF9OQU1FXG4gICkge1xuICAgIHRocm93IG5ldyBFcnJvcihcImNhcGFiaWxpdHlfc2VsZWN0aW9uX21pc3NpbmdcIik7XG4gIH1cbiAgbGV0IGFyZ3M6IHVua25vd247XG4gIHRyeSB7XG4gICAgYXJncyA9IEpTT04ucGFyc2UocmVwbHkuY2FsbHNbMF0uYXJndW1lbnRzKTtcbiAgfSBjYXRjaCB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwiaW52YWxpZF9jYXBhYmlsaXR5X3NlbGVjdGlvblwiKTtcbiAgfVxuICBjb25zdCBuYW1lcyA9IGFyZ3MgJiYgdHlwZW9mIGFyZ3MgPT09IFwib2JqZWN0XCJcbiAgICA/IChhcmdzIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+KS5uYW1lc1xuICAgIDogdW5kZWZpbmVkO1xuICBjb25zdCBhbGxvd2VkID0gbmV3IFNldChjYW5kaWRhdGVzLm1hcCgodG9vbCkgPT4gdG9vbC5uYW1lKSk7XG4gIGlmIChcbiAgICAhQXJyYXkuaXNBcnJheShuYW1lcykgfHwgbmFtZXMubGVuZ3RoID4gMTYgfHxcbiAgICBuYW1lcy5zb21lKChuYW1lKSA9PiB0eXBlb2YgbmFtZSAhPT0gXCJzdHJpbmdcIiB8fCAhYWxsb3dlZC5oYXMobmFtZSkpXG4gICkge1xuICAgIHRocm93IG5ldyBFcnJvcihcImludmFsaWRfY2FwYWJpbGl0eV9zZWxlY3Rpb25cIik7XG4gIH1cbiAgcmV0dXJuIFsuLi5uZXcgU2V0KG5hbWVzKV07XG59XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBRUEsT0FBTyxNQUFNLDRCQUE0Qiw0QkFBNEI7QUFFckUsMEVBQTBFLEdBQzFFLE9BQU8sU0FBUywyQkFDZCxRQUF3QixFQUN4QixVQUF1QjtFQUV2QixNQUFNLFFBQVEsV0FBVyxHQUFHLENBQUMsQ0FBQyxPQUFTLEtBQUssSUFBSTtFQUNoRCxPQUFPO0lBQ0wsVUFBVTtNQUNSO1FBQ0UsTUFBTTtRQUNOLFNBQ0UsQ0FBQyxrVUFBa1UsRUFDalUsS0FBSyxTQUFTLENBQUMsV0FBVyxHQUFHLENBQUMsQ0FBQyxPQUFTLENBQUM7WUFDdkMsTUFBTSxLQUFLLElBQUk7WUFDZixTQUFTLEtBQUssV0FBVztZQUN6QixZQUFZLEtBQUssVUFBVTtVQUM3QixDQUFDLEtBQ0Q7TUFDTjtTQUNHLFNBQVMsTUFBTSxDQUFDLENBQUMsVUFDbEIsUUFBUSxJQUFJLEtBQUssVUFBVSxRQUFRLElBQUksS0FBSyxhQUM1QyxLQUFLLENBQUMsQ0FBQztLQUNWO0lBQ0QsT0FBTztNQUFDO1FBQ04sTUFBTTtRQUNOLGFBQWE7UUFDYixZQUFZO1VBQ1YsTUFBTTtVQUNOLHNCQUFzQjtVQUN0QixZQUFZO1lBQ1YsT0FBTztjQUNMLE1BQU07Y0FDTixVQUFVO2NBQ1YsT0FBTztnQkFBRSxNQUFNO2dCQUFVLE1BQU07Y0FBTTtZQUN2QztVQUNGO1VBQ0EsVUFBVTtZQUFDO1dBQVE7UUFDckI7TUFDRjtLQUFFO0VBQ0o7QUFDRjtBQUVBLE9BQU8sU0FBUyx5QkFDZCxLQUFxQixFQUNyQixVQUF1QjtFQUV2QixJQUNFLE1BQU0sS0FBSyxFQUFFLFdBQVcsS0FDeEIsTUFBTSxLQUFLLENBQUMsRUFBRSxDQUFDLElBQUksS0FBSywyQkFDeEI7SUFDQSxNQUFNLElBQUksTUFBTTtFQUNsQjtFQUNBLElBQUk7RUFDSixJQUFJO0lBQ0YsT0FBTyxLQUFLLEtBQUssQ0FBQyxNQUFNLEtBQUssQ0FBQyxFQUFFLENBQUMsU0FBUztFQUM1QyxFQUFFLE9BQU07SUFDTixNQUFNLElBQUksTUFBTTtFQUNsQjtFQUNBLE1BQU0sUUFBUSxRQUFRLE9BQU8sU0FBUyxXQUNsQyxBQUFDLEtBQWlDLEtBQUssR0FDdkM7RUFDSixNQUFNLFVBQVUsSUFBSSxJQUFJLFdBQVcsR0FBRyxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUk7RUFDMUQsSUFDRSxDQUFDLE1BQU0sT0FBTyxDQUFDLFVBQVUsTUFBTSxNQUFNLEdBQUcsTUFDeEMsTUFBTSxJQUFJLENBQUMsQ0FBQyxPQUFTLE9BQU8sU0FBUyxZQUFZLENBQUMsUUFBUSxHQUFHLENBQUMsUUFDOUQ7SUFDQSxNQUFNLElBQUksTUFBTTtFQUNsQjtFQUNBLE9BQU87T0FBSSxJQUFJLElBQUk7R0FBTztBQUM1QiJ9
// denoCacheMetadata=12116039940086568689,13818148636370864826