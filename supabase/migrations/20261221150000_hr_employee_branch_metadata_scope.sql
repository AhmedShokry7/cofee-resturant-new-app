-- Branch managers may inspect an employee shared with one of their branches,
-- but the nested branch and role metadata must stay inside their own scope.
-- Preserve the later deployed function bodies by applying exact replacements.
do $migration$
declare
  v_definition text;
  v_old text;
  v_new text;
begin
  v_definition := pg_get_functiondef(
    'public.admin_hr_employees(text,uuid,text,text)'::regprocedure
  );

  v_old := $old$
            from identity.staff_roles sr
            join core.branches b on b.id = sr.branch_id
            where sr.staff_id = sm.id
$old$;
  v_new := $new$
            from identity.staff_roles sr
            join core.branches b on b.id = sr.branch_id
            where sr.staff_id = sm.id
              and identity.can_manage_branch(sr.branch_id)
$new$;
  if position(v_old in v_definition) = 0 then
    raise exception 'admin_hr_employees branch aggregation differs from expectation';
  end if;
  v_definition := replace(v_definition, v_old, v_new);

  v_old := $old$
            from identity.staff_roles sr
            join identity.roles r on r.id = sr.role_id
            where sr.staff_id = sm.id
$old$;
  v_new := $new$
            from identity.staff_roles sr
            join identity.roles r on r.id = sr.role_id
            where sr.staff_id = sm.id
              and identity.can_manage_branch(sr.branch_id)
$new$;
  if position(v_old in v_definition) = 0 then
    raise exception 'admin_hr_employees role aggregation differs from expectation';
  end if;
  v_definition := replace(v_definition, v_old, v_new);
  execute v_definition;

  v_definition := pg_get_functiondef(
    'public.admin_hr_employee(uuid)'::regprocedure
  );

  v_old := $old$
      from identity.staff_roles sr
      join identity.roles r on r.id = sr.role_id
      where sr.staff_id = sm.id
$old$;
  v_new := $new$
      from identity.staff_roles sr
      join identity.roles r on r.id = sr.role_id
      where sr.staff_id = sm.id
        and (v_self or identity.can_manage_branch(sr.branch_id))
$new$;
  if position(v_old in v_definition) = 0 then
    raise exception 'admin_hr_employee role aggregation differs from expectation';
  end if;
  v_definition := replace(v_definition, v_old, v_new);

  v_old := $old$
      from identity.staff_roles sr
      join core.branches b on b.id = sr.branch_id
      where sr.staff_id = sm.id
$old$;
  v_new := $new$
      from identity.staff_roles sr
      join core.branches b on b.id = sr.branch_id
      where sr.staff_id = sm.id
        and (v_self or identity.can_manage_branch(sr.branch_id))
$new$;
  if position(v_old in v_definition) = 0 then
    raise exception 'admin_hr_employee branch aggregation differs from expectation';
  end if;
  v_definition := replace(v_definition, v_old, v_new);
  execute v_definition;
end;
$migration$;

comment on function public.admin_hr_employees(text, uuid, text, text) is
  'Employee directory with employment file and only branch/role metadata the '
  'caller manages. Compensation is never part of this payload.';
comment on function public.admin_hr_employee(uuid) is
  'Employee file with permission-gated sensitive sections. Non-self branch '
  'and role metadata is limited to branches the caller manages.';

notify pgrst, 'reload schema';
