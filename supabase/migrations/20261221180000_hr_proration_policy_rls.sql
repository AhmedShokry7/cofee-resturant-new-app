-- Policy versions are available only through the permission-checked,
-- security-definer HR RPCs. Authenticated clients receive no direct table
-- grants and no direct RLS policy.
alter table hr.payroll_proration_policy_versions enable row level security;
revoke all on table hr.payroll_proration_policy_versions
  from public, anon, authenticated;

comment on table hr.payroll_proration_policy_versions is
  'Versioned sourced payroll proration rules. Direct access is denied; use the '
  'all-branch, maker-checker HR policy RPCs.';
