-- Structural and privilege contract for the dedicated durable inventory read.
do $test$
declare
  v_function regprocedure := to_regprocedure(
    'public.admin_ai_agent_task_delegate_inventory_metrics(uuid,text,uuid,uuid,text,bigint)'
  );
  v_definition text;
begin
  if v_function is null then
    raise exception 'durable inventory metrics adapter is missing';
  end if;
  v_definition := pg_get_functiondef(v_function);
  if v_definition not like '%admin_ai_agent_task_delegate_authorize%'
     or v_definition not like '%get_inventory_metrics%'
     or v_definition not like '%admin_ai_staff_can_manage_branch%'
     or v_definition not like '%inventory.raw_material_stock%'
     or v_definition not like '%inventory.raw_material_movements%' then
    raise exception 'inventory adapter is missing authorization or scoped source checks';
  end if;
  if has_function_privilege(
       'authenticated', v_function, 'EXECUTE'
     ) or has_function_privilege('anon', v_function, 'EXECUTE') then
    raise exception 'inventory adapter is callable by a client role';
  end if;
  if not has_function_privilege('service_role', v_function, 'EXECUTE') then
    raise exception 'inventory adapter is unavailable to the delegated worker';
  end if;
end;
$test$;
