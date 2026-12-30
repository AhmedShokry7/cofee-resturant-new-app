-- Apply only after the Edge worker has been rolled back to a version that does
-- not dispatch get_inventory_metrics.
drop function if exists public.admin_ai_agent_task_delegate_inventory_metrics(
  uuid, text, uuid, uuid, text, bigint
);
