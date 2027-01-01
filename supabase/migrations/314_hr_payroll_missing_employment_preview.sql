-- Include active staff without an HR employment record in payroll preview's
-- missing-data list. They remain ineligible for payroll generation.
do $migration$
declare
  v_definition text := pg_get_functiondef(
    'public.admin_hr_preview_payroll(integer,integer)'::regprocedure
  );
  v_old text := $old$
    from identity.staff_members sm
    join hr.employment_records e on e.staff_id = sm.id
   where sm.status = 'active'
     and coalesce(e.employment_status, 'active') <> 'terminated'
     and not exists (
       select 1 from hr.compensations c
        where c.staff_id = sm.id
          and c.effective_from <= v_period_end
          and (c.effective_to is null or c.effective_to >= v_start)
     );
$old$;
  v_new text := $new$
    from identity.staff_members sm
    left join hr.employment_records e on e.staff_id = sm.id
   where sm.status = 'active'
     and coalesce(e.employment_status, 'active') <> 'terminated'
     and (
       e.staff_id is null
       or not exists (
         select 1 from hr.compensations c
          where c.staff_id = sm.id
            and c.effective_from <= v_period_end
            and (c.effective_to is null or c.effective_to >= v_start)
       )
     );
$new$;
  v_old_reason text := '''reason'', ''no compensation covering the period''';
begin
  -- Zurich already has the intended missing-employment branch. This exact
  -- live-definition guard records the migration without replacing that body.
  -- A different definition still goes through the old-source guard below.
  if md5(v_definition) = '2b68bfe45b3a2d744b56bfbfddf968bf' then
    return;
  end if;
  if position(v_old in v_definition) = 0 then
    raise exception
      'admin_hr_preview_payroll missing-data query differs from migration expectation';
  end if;
  if position(v_old_reason in v_definition) = 0 then
    raise exception
      'admin_hr_preview_payroll missing-data reason differs from migration expectation';
  end if;

  v_definition := replace(v_definition, v_old, v_new);
  v_definition := replace(v_definition, v_old_reason,
    '''reason'', case when e.staff_id is null then ''no employment record'' '
      || 'else ''no compensation covering the period'' end'
  );

  execute v_definition;
end;
$migration$;

comment on function public.admin_hr_preview_payroll(integer, integer) is
  'Permission-scoped preview; active staff without an employment record are '
  'listed as missing data and remain ineligible.';

notify pgrst, 'reload schema';
