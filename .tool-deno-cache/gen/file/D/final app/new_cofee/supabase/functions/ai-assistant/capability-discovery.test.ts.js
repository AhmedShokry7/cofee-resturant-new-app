import { ADMIN_AGENT_TOOLS } from "./admin-agent.ts";
import { buildWriteDiscoveryRequest, parseWriteDiscoveryReply } from "./capability-discovery.ts";
function assert(value, message = "assertion failed") {
  if (!value) throw new Error(message);
}
const candidates = ADMIN_AGENT_TOOLS.filter((tool)=>tool.risk === "write_preview");
Deno.test("discovery request exposes reviewed preview metadata without business execution", ()=>{
  const request = buildWriteDiscoveryRequest([
    {
      role: "system",
      content: "private production prompt"
    },
    {
      role: "user",
      content: "Create a product"
    }
  ], candidates);
  assert(request.tools.length === 1);
  assert(request.tools[0].parameters.properties.names.items.enum.length === candidates.length);
  assert(request.messages.length === 2);
  assert(!JSON.stringify(request).includes("private production prompt"));
  assert(JSON.stringify(request).includes("prepare_product_creation"));
});
Deno.test("discovery parser accepts only a single reviewed selection", ()=>{
  const selected = parseWriteDiscoveryReply({
    calls: [
      {
        id: "plan",
        name: "select_write_capabilities",
        arguments: '{"names":["prepare_product_creation","prepare_product_creation"]}'
      }
    ]
  }, candidates);
  assert(selected.length === 1 && selected[0] === "prepare_product_creation");
  for (const argumentsText of [
    '{"names":["run_sql"]}',
    '{"names":"prepare_product_creation"}',
    "not json"
  ]){
    let rejected = false;
    try {
      parseWriteDiscoveryReply({
        calls: [
          {
            id: "plan",
            name: "select_write_capabilities",
            arguments: argumentsText
          }
        ]
      }, candidates);
    } catch  {
      rejected = true;
    }
    assert(rejected);
  }
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvY2FwYWJpbGl0eS1kaXNjb3ZlcnkudGVzdC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyJpbXBvcnQgeyBBRE1JTl9BR0VOVF9UT09MUyB9IGZyb20gXCIuL2FkbWluLWFnZW50LnRzXCI7XG5pbXBvcnQge1xuICBidWlsZFdyaXRlRGlzY292ZXJ5UmVxdWVzdCxcbiAgcGFyc2VXcml0ZURpc2NvdmVyeVJlcGx5LFxufSBmcm9tIFwiLi9jYXBhYmlsaXR5LWRpc2NvdmVyeS50c1wiO1xuXG5mdW5jdGlvbiBhc3NlcnQodmFsdWU6IHVua25vd24sIG1lc3NhZ2UgPSBcImFzc2VydGlvbiBmYWlsZWRcIik6IGFzc2VydHMgdmFsdWUge1xuICBpZiAoIXZhbHVlKSB0aHJvdyBuZXcgRXJyb3IobWVzc2FnZSk7XG59XG5cbmNvbnN0IGNhbmRpZGF0ZXMgPSBBRE1JTl9BR0VOVF9UT09MUy5maWx0ZXIoKHRvb2wpID0+XG4gIHRvb2wucmlzayA9PT0gXCJ3cml0ZV9wcmV2aWV3XCJcbik7XG5cbkRlbm8udGVzdChcImRpc2NvdmVyeSByZXF1ZXN0IGV4cG9zZXMgcmV2aWV3ZWQgcHJldmlldyBtZXRhZGF0YSB3aXRob3V0IGJ1c2luZXNzIGV4ZWN1dGlvblwiLCAoKSA9PiB7XG4gIGNvbnN0IHJlcXVlc3QgPSBidWlsZFdyaXRlRGlzY292ZXJ5UmVxdWVzdChbXG4gICAgeyByb2xlOiBcInN5c3RlbVwiLCBjb250ZW50OiBcInByaXZhdGUgcHJvZHVjdGlvbiBwcm9tcHRcIiB9LFxuICAgIHsgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiQ3JlYXRlIGEgcHJvZHVjdFwiIH0sXG4gIF0sIGNhbmRpZGF0ZXMpO1xuICBhc3NlcnQocmVxdWVzdC50b29scy5sZW5ndGggPT09IDEpO1xuICBhc3NlcnQoXG4gICAgcmVxdWVzdC50b29sc1swXS5wYXJhbWV0ZXJzLnByb3BlcnRpZXMubmFtZXMuaXRlbXMuZW51bS5sZW5ndGggPT09XG4gICAgICBjYW5kaWRhdGVzLmxlbmd0aCxcbiAgKTtcbiAgYXNzZXJ0KHJlcXVlc3QubWVzc2FnZXMubGVuZ3RoID09PSAyKTtcbiAgYXNzZXJ0KCFKU09OLnN0cmluZ2lmeShyZXF1ZXN0KS5pbmNsdWRlcyhcInByaXZhdGUgcHJvZHVjdGlvbiBwcm9tcHRcIikpO1xuICBhc3NlcnQoSlNPTi5zdHJpbmdpZnkocmVxdWVzdCkuaW5jbHVkZXMoXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIikpO1xufSk7XG5cbkRlbm8udGVzdChcImRpc2NvdmVyeSBwYXJzZXIgYWNjZXB0cyBvbmx5IGEgc2luZ2xlIHJldmlld2VkIHNlbGVjdGlvblwiLCAoKSA9PiB7XG4gIGNvbnN0IHNlbGVjdGVkID0gcGFyc2VXcml0ZURpc2NvdmVyeVJlcGx5KHtcbiAgICBjYWxsczogW3tcbiAgICAgIGlkOiBcInBsYW5cIixcbiAgICAgIG5hbWU6IFwic2VsZWN0X3dyaXRlX2NhcGFiaWxpdGllc1wiLFxuICAgICAgYXJndW1lbnRzOlxuICAgICAgICAne1wibmFtZXNcIjpbXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIixcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwiXX0nLFxuICAgIH1dLFxuICB9LCBjYW5kaWRhdGVzKTtcbiAgYXNzZXJ0KHNlbGVjdGVkLmxlbmd0aCA9PT0gMSAmJiBzZWxlY3RlZFswXSA9PT0gXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIik7XG4gIGZvciAoXG4gICAgY29uc3QgYXJndW1lbnRzVGV4dCBvZiBbXG4gICAgICAne1wibmFtZXNcIjpbXCJydW5fc3FsXCJdfScsXG4gICAgICAne1wibmFtZXNcIjpcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwifScsXG4gICAgICBcIm5vdCBqc29uXCIsXG4gICAgXVxuICApIHtcbiAgICBsZXQgcmVqZWN0ZWQgPSBmYWxzZTtcbiAgICB0cnkge1xuICAgICAgcGFyc2VXcml0ZURpc2NvdmVyeVJlcGx5KHtcbiAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgaWQ6IFwicGxhblwiLFxuICAgICAgICAgIG5hbWU6IFwic2VsZWN0X3dyaXRlX2NhcGFiaWxpdGllc1wiLFxuICAgICAgICAgIGFyZ3VtZW50czogYXJndW1lbnRzVGV4dCxcbiAgICAgICAgfV0sXG4gICAgICB9LCBjYW5kaWRhdGVzKTtcbiAgICB9IGNhdGNoIHtcbiAgICAgIHJlamVjdGVkID0gdHJ1ZTtcbiAgICB9XG4gICAgYXNzZXJ0KHJlamVjdGVkKTtcbiAgfVxufSk7XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsU0FBUyxpQkFBaUIsUUFBUSxtQkFBbUI7QUFDckQsU0FDRSwwQkFBMEIsRUFDMUIsd0JBQXdCLFFBQ25CLDRCQUE0QjtBQUVuQyxTQUFTLE9BQU8sS0FBYyxFQUFFLFVBQVUsa0JBQWtCO0VBQzFELElBQUksQ0FBQyxPQUFPLE1BQU0sSUFBSSxNQUFNO0FBQzlCO0FBRUEsTUFBTSxhQUFhLGtCQUFrQixNQUFNLENBQUMsQ0FBQyxPQUMzQyxLQUFLLElBQUksS0FBSztBQUdoQixLQUFLLElBQUksQ0FBQyxrRkFBa0Y7RUFDMUYsTUFBTSxVQUFVLDJCQUEyQjtJQUN6QztNQUFFLE1BQU07TUFBVSxTQUFTO0lBQTRCO0lBQ3ZEO01BQUUsTUFBTTtNQUFRLFNBQVM7SUFBbUI7R0FDN0MsRUFBRTtFQUNILE9BQU8sUUFBUSxLQUFLLENBQUMsTUFBTSxLQUFLO0VBQ2hDLE9BQ0UsUUFBUSxLQUFLLENBQUMsRUFBRSxDQUFDLFVBQVUsQ0FBQyxVQUFVLENBQUMsS0FBSyxDQUFDLEtBQUssQ0FBQyxJQUFJLENBQUMsTUFBTSxLQUM1RCxXQUFXLE1BQU07RUFFckIsT0FBTyxRQUFRLFFBQVEsQ0FBQyxNQUFNLEtBQUs7RUFDbkMsT0FBTyxDQUFDLEtBQUssU0FBUyxDQUFDLFNBQVMsUUFBUSxDQUFDO0VBQ3pDLE9BQU8sS0FBSyxTQUFTLENBQUMsU0FBUyxRQUFRLENBQUM7QUFDMUM7QUFFQSxLQUFLLElBQUksQ0FBQyw2REFBNkQ7RUFDckUsTUFBTSxXQUFXLHlCQUF5QjtJQUN4QyxPQUFPO01BQUM7UUFDTixJQUFJO1FBQ0osTUFBTTtRQUNOLFdBQ0U7TUFDSjtLQUFFO0VBQ0osR0FBRztFQUNILE9BQU8sU0FBUyxNQUFNLEtBQUssS0FBSyxRQUFRLENBQUMsRUFBRSxLQUFLO0VBQ2hELEtBQ0UsTUFBTSxpQkFBaUI7SUFDckI7SUFDQTtJQUNBO0dBQ0QsQ0FDRDtJQUNBLElBQUksV0FBVztJQUNmLElBQUk7TUFDRix5QkFBeUI7UUFDdkIsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXO1VBQ2I7U0FBRTtNQUNKLEdBQUc7SUFDTCxFQUFFLE9BQU07TUFDTixXQUFXO0lBQ2I7SUFDQSxPQUFPO0VBQ1Q7QUFDRiJ9
// denoCacheMetadata=9629343331263719913,4569481336875395385