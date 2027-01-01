import { scanHrRpcNames } from "./hr_rpc_surface_scan.ts";

const actual = scanHrRpcNames(`
  client.rpc('admin_hr_direct', params: {'label': 'not_an_rpc'});
  await client.rpc(
    kind == 'overtime'
      ? 'admin_hr_overtime_assignment'
      : 'admin_hr_adjustment_with_consent',
    params: {'p_kind': kind},
  );
  client.rpc(
    functionName,
    params: {'fallback': 'hr_not_a_called_function'},
  );
  client.rpc('other_function', params: const {});
`);
const expected = [
  "admin_hr_adjustment_with_consent",
  "admin_hr_direct",
  "admin_hr_overtime_assignment",
];
if (JSON.stringify(actual) !== JSON.stringify(expected)) {
  throw new Error(`RPC scan mismatch: ${JSON.stringify(actual)}`);
}
console.log(
  "HR RPC scanner captures conditional RPC names and excludes params",
);
