import { createCapabilityRegistry } from "./capability-registry.ts";
function assert(value) {
  if (!value) throw new Error("assertion failed");
}
const read = {
  name: "read_sales",
  description: "Read authorized sales metrics.",
  parameters: {
    type: "object",
    properties: {}
  },
  permission: "sales.read",
  risk: "read_only",
  rpc: "admin_sales_metrics",
  domain: "sales",
  args: ()=>({})
};
const preview = {
  name: "prepare_campaign",
  description: "Prepare a campaign draft preview.",
  parameters: {
    type: "object",
    properties: {}
  },
  permission: "marketing.write",
  risk: "write_preview",
  rpc: "admin_campaign_preview",
  domain: "marketing",
  args: ()=>({})
};
Deno.test("capability registry supports metadata based discovery", ()=>{
  const registry = createCapabilityRegistry([
    read,
    preview
  ]);
  assert(registry.all().length === 2);
  assert(registry.find("read_sales")?.name === read.name);
  assert(registry.discover({
    domain: "marketing"
  })[0]?.name === preview.name);
  assert(registry.discover({
    risk: "read_only"
  })[0]?.name === read.name);
  assert(registry.discover({
    permission: "marketing.write"
  })[0]?.name === preview.name);
  assert(registry.discover({
    domain: "sales"
  })[0]?.name === read.name);
});
Deno.test("capability registry rejects duplicate and malformed entries", ()=>{
  let duplicateRejected = false;
  try {
    createCapabilityRegistry([
      read,
      read
    ]);
  } catch  {
    duplicateRejected = true;
  }
  assert(duplicateRejected);
  let invalidNameRejected = false;
  try {
    createCapabilityRegistry([
      {
        ...read,
        name: "Bad Name"
      }
    ]);
  } catch  {
    invalidNameRejected = true;
  }
  assert(invalidNameRejected);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvY2FwYWJpbGl0eS1yZWdpc3RyeS50ZXN0LnRzIl0sInNvdXJjZXNDb250ZW50IjpbImltcG9ydCB7IGNyZWF0ZUNhcGFiaWxpdHlSZWdpc3RyeSB9IGZyb20gXCIuL2NhcGFiaWxpdHktcmVnaXN0cnkudHNcIjtcblxuZnVuY3Rpb24gYXNzZXJ0KHZhbHVlOiB1bmtub3duKTogYXNzZXJ0cyB2YWx1ZSB7XG4gIGlmICghdmFsdWUpIHRocm93IG5ldyBFcnJvcihcImFzc2VydGlvbiBmYWlsZWRcIik7XG59XG5cbmNvbnN0IHJlYWQgPSB7XG4gIG5hbWU6IFwicmVhZF9zYWxlc1wiLFxuICBkZXNjcmlwdGlvbjogXCJSZWFkIGF1dGhvcml6ZWQgc2FsZXMgbWV0cmljcy5cIixcbiAgcGFyYW1ldGVyczogeyB0eXBlOiBcIm9iamVjdFwiLCBwcm9wZXJ0aWVzOiB7fSB9LFxuICBwZXJtaXNzaW9uOiBcInNhbGVzLnJlYWRcIixcbiAgcmlzazogXCJyZWFkX29ubHlcIiBhcyBjb25zdCxcbiAgcnBjOiBcImFkbWluX3NhbGVzX21ldHJpY3NcIixcbiAgZG9tYWluOiBcInNhbGVzXCIsXG4gIGFyZ3M6ICgpID0+ICh7fSksXG59O1xuY29uc3QgcHJldmlldyA9IHtcbiAgbmFtZTogXCJwcmVwYXJlX2NhbXBhaWduXCIsXG4gIGRlc2NyaXB0aW9uOiBcIlByZXBhcmUgYSBjYW1wYWlnbiBkcmFmdCBwcmV2aWV3LlwiLFxuICBwYXJhbWV0ZXJzOiB7IHR5cGU6IFwib2JqZWN0XCIsIHByb3BlcnRpZXM6IHt9IH0sXG4gIHBlcm1pc3Npb246IFwibWFya2V0aW5nLndyaXRlXCIsXG4gIHJpc2s6IFwid3JpdGVfcHJldmlld1wiIGFzIGNvbnN0LFxuICBycGM6IFwiYWRtaW5fY2FtcGFpZ25fcHJldmlld1wiLFxuICBkb21haW46IFwibWFya2V0aW5nXCIsXG4gIGFyZ3M6ICgpID0+ICh7fSksXG59O1xuXG5EZW5vLnRlc3QoXCJjYXBhYmlsaXR5IHJlZ2lzdHJ5IHN1cHBvcnRzIG1ldGFkYXRhIGJhc2VkIGRpc2NvdmVyeVwiLCAoKSA9PiB7XG4gIGNvbnN0IHJlZ2lzdHJ5ID0gY3JlYXRlQ2FwYWJpbGl0eVJlZ2lzdHJ5KFtyZWFkLCBwcmV2aWV3XSk7XG4gIGFzc2VydChyZWdpc3RyeS5hbGwoKS5sZW5ndGggPT09IDIpO1xuICBhc3NlcnQocmVnaXN0cnkuZmluZChcInJlYWRfc2FsZXNcIik/Lm5hbWUgPT09IHJlYWQubmFtZSk7XG4gIGFzc2VydChyZWdpc3RyeS5kaXNjb3Zlcih7IGRvbWFpbjogXCJtYXJrZXRpbmdcIiB9KVswXT8ubmFtZSA9PT0gcHJldmlldy5uYW1lKTtcbiAgYXNzZXJ0KHJlZ2lzdHJ5LmRpc2NvdmVyKHsgcmlzazogXCJyZWFkX29ubHlcIiB9KVswXT8ubmFtZSA9PT0gcmVhZC5uYW1lKTtcbiAgYXNzZXJ0KFxuICAgIHJlZ2lzdHJ5LmRpc2NvdmVyKHsgcGVybWlzc2lvbjogXCJtYXJrZXRpbmcud3JpdGVcIiB9KVswXT8ubmFtZSA9PT1cbiAgICAgIHByZXZpZXcubmFtZSxcbiAgKTtcbiAgYXNzZXJ0KHJlZ2lzdHJ5LmRpc2NvdmVyKHsgZG9tYWluOiBcInNhbGVzXCIgfSlbMF0/Lm5hbWUgPT09IHJlYWQubmFtZSk7XG59KTtcblxuRGVuby50ZXN0KFwiY2FwYWJpbGl0eSByZWdpc3RyeSByZWplY3RzIGR1cGxpY2F0ZSBhbmQgbWFsZm9ybWVkIGVudHJpZXNcIiwgKCkgPT4ge1xuICBsZXQgZHVwbGljYXRlUmVqZWN0ZWQgPSBmYWxzZTtcbiAgdHJ5IHtcbiAgICBjcmVhdGVDYXBhYmlsaXR5UmVnaXN0cnkoW3JlYWQsIHJlYWRdKTtcbiAgfSBjYXRjaCB7XG4gICAgZHVwbGljYXRlUmVqZWN0ZWQgPSB0cnVlO1xuICB9XG4gIGFzc2VydChkdXBsaWNhdGVSZWplY3RlZCk7XG4gIGxldCBpbnZhbGlkTmFtZVJlamVjdGVkID0gZmFsc2U7XG4gIHRyeSB7XG4gICAgY3JlYXRlQ2FwYWJpbGl0eVJlZ2lzdHJ5KFt7IC4uLnJlYWQsIG5hbWU6IFwiQmFkIE5hbWVcIiB9XSk7XG4gIH0gY2F0Y2gge1xuICAgIGludmFsaWROYW1lUmVqZWN0ZWQgPSB0cnVlO1xuICB9XG4gIGFzc2VydChpbnZhbGlkTmFtZVJlamVjdGVkKTtcbn0pO1xuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLFNBQVMsd0JBQXdCLFFBQVEsMkJBQTJCO0FBRXBFLFNBQVMsT0FBTyxLQUFjO0VBQzVCLElBQUksQ0FBQyxPQUFPLE1BQU0sSUFBSSxNQUFNO0FBQzlCO0FBRUEsTUFBTSxPQUFPO0VBQ1gsTUFBTTtFQUNOLGFBQWE7RUFDYixZQUFZO0lBQUUsTUFBTTtJQUFVLFlBQVksQ0FBQztFQUFFO0VBQzdDLFlBQVk7RUFDWixNQUFNO0VBQ04sS0FBSztFQUNMLFFBQVE7RUFDUixNQUFNLElBQU0sQ0FBQyxDQUFDLENBQUM7QUFDakI7QUFDQSxNQUFNLFVBQVU7RUFDZCxNQUFNO0VBQ04sYUFBYTtFQUNiLFlBQVk7SUFBRSxNQUFNO0lBQVUsWUFBWSxDQUFDO0VBQUU7RUFDN0MsWUFBWTtFQUNaLE1BQU07RUFDTixLQUFLO0VBQ0wsUUFBUTtFQUNSLE1BQU0sSUFBTSxDQUFDLENBQUMsQ0FBQztBQUNqQjtBQUVBLEtBQUssSUFBSSxDQUFDLHlEQUF5RDtFQUNqRSxNQUFNLFdBQVcseUJBQXlCO0lBQUM7SUFBTTtHQUFRO0VBQ3pELE9BQU8sU0FBUyxHQUFHLEdBQUcsTUFBTSxLQUFLO0VBQ2pDLE9BQU8sU0FBUyxJQUFJLENBQUMsZUFBZSxTQUFTLEtBQUssSUFBSTtFQUN0RCxPQUFPLFNBQVMsUUFBUSxDQUFDO0lBQUUsUUFBUTtFQUFZLEVBQUUsQ0FBQyxFQUFFLEVBQUUsU0FBUyxRQUFRLElBQUk7RUFDM0UsT0FBTyxTQUFTLFFBQVEsQ0FBQztJQUFFLE1BQU07RUFBWSxFQUFFLENBQUMsRUFBRSxFQUFFLFNBQVMsS0FBSyxJQUFJO0VBQ3RFLE9BQ0UsU0FBUyxRQUFRLENBQUM7SUFBRSxZQUFZO0VBQWtCLEVBQUUsQ0FBQyxFQUFFLEVBQUUsU0FDdkQsUUFBUSxJQUFJO0VBRWhCLE9BQU8sU0FBUyxRQUFRLENBQUM7SUFBRSxRQUFRO0VBQVEsRUFBRSxDQUFDLEVBQUUsRUFBRSxTQUFTLEtBQUssSUFBSTtBQUN0RTtBQUVBLEtBQUssSUFBSSxDQUFDLCtEQUErRDtFQUN2RSxJQUFJLG9CQUFvQjtFQUN4QixJQUFJO0lBQ0YseUJBQXlCO01BQUM7TUFBTTtLQUFLO0VBQ3ZDLEVBQUUsT0FBTTtJQUNOLG9CQUFvQjtFQUN0QjtFQUNBLE9BQU87RUFDUCxJQUFJLHNCQUFzQjtFQUMxQixJQUFJO0lBQ0YseUJBQXlCO01BQUM7UUFBRSxHQUFHLElBQUk7UUFBRSxNQUFNO01BQVc7S0FBRTtFQUMxRCxFQUFFLE9BQU07SUFDTixzQkFBc0I7RUFDeEI7RUFDQSxPQUFPO0FBQ1QifQ==
// denoCacheMetadata=12788390291305846056,8318725972001657467