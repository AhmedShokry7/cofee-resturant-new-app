-- Trigger functions do not need client EXECUTE grants. Keep this internal
-- implementation detail inaccessible through authenticated RPC invocation.
revoke all on function hr.prevent_employment_history_mutation()
  from public, anon, authenticated;
