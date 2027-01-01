-- Give the employee a private way to record a challenge to an Article 91
-- adjustment. A pending internal appeal suspends future payroll claiming.
create table hr.deduction_appeals (
  id uuid primary key default extensions.gen_random_uuid(),
  adjustment_id uuid not null
    references hr.adjustments(id) on delete restrict,
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  reason text not null check (btrim(reason) <> ''),
  status text not null default 'pending_review'
    check (status in ('pending_review','worker_withdrew','employer_upheld')),
  created_at timestamptz not null default now(),
  reviewed_by uuid references identity.staff_members(id) on delete set null,
  reviewed_at timestamptz,
  review_note text not null default '',
  constraint ck_hr_deduction_appeal_review check (
    (status = 'pending_review' and reviewed_at is null)
    or (status <> 'pending_review' and reviewed_at is not null)
  )
);
create index ix_hr_deduction_appeals_status
  on hr.deduction_appeals(status, created_at desc);
create unique index uq_hr_deduction_appeals_pending
  on hr.deduction_appeals(adjustment_id)
  where status = 'pending_review';
alter table hr.deduction_appeals enable row level security;
revoke all on hr.deduction_appeals from public, anon, authenticated;
grant all on hr.deduction_appeals to service_role;

create or replace function public.hr_my_damage_deductions()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_staff uuid := hr.my_staff_id();
  v_result jsonb;
begin
  if v_staff is null then
    raise exception 'active employee profile required' using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'adjustment_id', a.id,
    'source_id', a.source_id,
    'amount', a.amount,
    'effective_date', a.effective_date,
    'reason', a.reason,
    'status', a.status,
    'claimed', a.payroll_run_id is not null,
    'worker_notified_at', d.worker_notified_at,
    'appeal_id', appeal.id,
    'appeal_status', appeal.status,
    'appeal_reason', appeal.reason,
    'appeal_created_at', appeal.created_at
  ) order by a.effective_date desc, a.created_at desc), '[]'::jsonb)
    into v_result
    from hr.adjustments a
    join hr.cashier_discrepancies d on d.id = a.source_id
    left join lateral (
      select recent.* from hr.deduction_appeals recent
       where recent.adjustment_id = a.id
       order by recent.created_at desc, recent.id desc limit 1
    ) appeal on true
   where a.staff_id = v_staff
     and a.kind = 'deduction'
     and a.source_type = 'cashier_discrepancy';
  return v_result;
end;
$fn$;
revoke all on function public.hr_my_damage_deductions() from public, anon;
grant execute on function public.hr_my_damage_deductions() to authenticated;

create or replace function public.hr_appeal_my_damage_deduction(
  p_adjustment_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_staff uuid := hr.my_staff_id();
  v_adjustment hr.adjustments%rowtype;
  v_appeal uuid;
  v_reason text := left(btrim(coalesce(p_reason, '')), 2000);
begin
  if v_staff is null then
    raise exception 'active employee profile required' using errcode = '42501';
  end if;
  if v_reason = '' then
    raise exception 'describe the charge or amount being challenged'
      using errcode = '22023';
  end if;
  select * into v_adjustment
    from hr.adjustments a
   where a.id = p_adjustment_id
     and a.staff_id = v_staff
     and a.kind = 'deduction'
     and a.source_type = 'cashier_discrepancy'
   for update;
  if not found then
    raise exception 'damage deduction not found for the current employee'
      using errcode = 'P0002';
  end if;
  if not exists (
    select 1 from hr.cashier_discrepancies d
     where d.id = v_adjustment.source_id
       and d.worker_notified_at is not null
  ) then
    raise exception 'the employer notification date is not recorded'
      using errcode = '23514';
  end if;
  if exists (select 1 from hr.deduction_appeals a
              where a.adjustment_id = v_adjustment.id
                and a.status = 'pending_review') then
    raise exception 'an appeal is already under review for this deduction'
      using errcode = '23505';
  end if;
  insert into hr.deduction_appeals(adjustment_id,staff_id,reason)
  values (v_adjustment.id,v_staff,v_reason)
  returning id into v_appeal;
  perform identity.audit(
    'hr.deduction.appeal', 'adjustment', v_adjustment.id, null,
    jsonb_build_object('appeal_id',v_appeal,'reason',v_reason), null);
  return jsonb_build_object('id',v_appeal,'status','pending_review');
end;
$fn$;
revoke all on function public.hr_appeal_my_damage_deduction(uuid,text)
  from public, anon;
grant execute on function public.hr_appeal_my_damage_deduction(uuid,text)
  to authenticated;

create or replace function public.hr_withdraw_my_damage_appeal(
  p_appeal_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_staff uuid := hr.my_staff_id();
  v_reason text := left(btrim(coalesce(p_reason, '')), 500);
  v_appeal hr.deduction_appeals%rowtype;
begin
  if v_staff is null then
    raise exception 'active employee profile required' using errcode = '42501';
  end if;
  if v_reason = '' then
    raise exception 'a withdrawal note is required' using errcode = '22023';
  end if;
  select * into v_appeal
    from hr.deduction_appeals a
   where a.id = p_appeal_id and a.staff_id = v_staff
   for update;
  if not found or v_appeal.status <> 'pending_review' then
    raise exception 'pending appeal not found for the current employee'
      using errcode = 'P0002';
  end if;
  update hr.deduction_appeals
     set status = 'worker_withdrew', reviewed_at = now(), review_note = v_reason
   where id = v_appeal.id;
  perform identity.audit(
    'hr.deduction.appeal.withdraw', 'adjustment', v_appeal.adjustment_id,
    jsonb_build_object('status','pending_review'),
    jsonb_build_object('status','worker_withdrew','note',v_reason), null);
  return jsonb_build_object('id',v_appeal.id,'status','worker_withdrew');
end;
$fn$;
revoke all on function public.hr_withdraw_my_damage_appeal(uuid,text)
  from public, anon;
grant execute on function public.hr_withdraw_my_damage_appeal(uuid,text)
  to authenticated;

create or replace function public.admin_hr_review_damage_deduction_appeal(
  p_appeal_id uuid,
  p_note text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_appeal hr.deduction_appeals%rowtype;
  v_branch uuid;
  v_note text := left(btrim(coalesce(p_note, '')), 1000);
begin
  v_me := hr.require_permission('hr.finance.adjust');
  if v_note = '' then
    raise exception 'record the independent review outcome'
      using errcode = '22023';
  end if;
  select * into v_appeal
    from hr.deduction_appeals a
   where a.id = p_appeal_id
   for update;
  if not found or v_appeal.status <> 'pending_review' then
    raise exception 'pending appeal not found' using errcode = 'P0002';
  end if;
  perform hr.assert_staff_access(v_appeal.staff_id);
  select d.branch_id into v_branch
    from hr.adjustments a
    join hr.cashier_discrepancies d on d.id = a.source_id
   where a.id = v_appeal.adjustment_id;
  if v_branch is null or not identity.can_manage_branch(v_branch) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if v_appeal.staff_id = v_me and not hr.is_owner() then
    raise exception 'an employee cannot review their own appeal' using errcode = '42501';
  end if;
  update hr.deduction_appeals
     set status = 'employer_upheld', reviewed_by = v_me,
         reviewed_at = now(), review_note = v_note
   where id = v_appeal.id;
  perform identity.audit(
    'hr.deduction.appeal.review', 'adjustment', v_appeal.adjustment_id,
    jsonb_build_object('status','pending_review'),
    jsonb_build_object('status','employer_upheld','note',v_note),v_branch);
  return jsonb_build_object('id',v_appeal.id,'status','employer_upheld');
end;
$fn$;
revoke all on function public.admin_hr_review_damage_deduction_appeal(uuid,text)
  from public, anon;
grant execute on function public.admin_hr_review_damage_deduction_appeal(uuid,text)
  to authenticated;

-- Dynamically retain the existing guarded payroll bodies while exposing an
-- actionable preview state for a worker appeal filed before the payroll run.
do $migration$
declare
  v_generate text;
  v_preview text;
  v_preview_target regprocedure;
  v_adjustments text;
  v_old text;
  v_new text;
begin
  v_generate := pg_get_functiondef(
    'public.admin_hr_generate_payroll(integer,integer,text)'::regprocedure);
  v_old := E'      if v_adj.kind = ''deduction'' then';
  v_new := E'      if exists (select 1 from hr.deduction_appeals appeal\n                   where appeal.adjustment_id = v_adj.id\n                     and appeal.status = ''pending_review'') then\n        continue;\n      end if;\n      if v_adj.kind = ''deduction'' then';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'worker appeal guard: payroll adjustment loop changed';
  end if;
  execute replace(v_generate, v_old, v_new);

  v_preview_target := coalesce(
    to_regprocedure(
      'public.admin_hr_preview_payroll_legacy_employment_gap(integer,integer)'),
    to_regprocedure('public.admin_hr_preview_payroll(integer,integer)')
  );
  if v_preview_target is null then
    raise exception 'worker appeal guard: payroll preview function is missing';
  end if;
  v_preview := pg_get_functiondef(v_preview_target);
  v_adjustments := pg_get_functiondef(
    'public.admin_hr_adjustments(text,uuid,text,integer)'::regprocedure);
  v_old := E'      if v_adj_row.kind = ''deduction'' then';
  v_new := E'      if exists (select 1 from hr.deduction_appeals appeal\n                   where appeal.adjustment_id = v_adj_row.id\n                     and appeal.status = ''pending_review'') then\n        v_lines := v_lines || jsonb_build_object(\n          ''kind'',''deduction'',''state'',''worker_appeal_review'',\n          ''label'',left(v_adj_row.reason,120),''amount'',v_adj_row.amount);\n        continue;\n      end if;\n      if v_adj_row.kind = ''deduction'' then';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'worker appeal guard: payroll preview adjustment loop changed';
  end if;
  execute replace(v_preview, v_old, v_new);

  v_old := '''review_note'', a.review_note';
  v_new := E'''appeal_id'', (select appeal.id from hr.deduction_appeals appeal\n             where appeal.adjustment_id = a.id\n             order by appeal.created_at desc, appeal.id desc limit 1),\n          ''appeal_status'', (select appeal.status from hr.deduction_appeals appeal\n             where appeal.adjustment_id = a.id\n             order by appeal.created_at desc, appeal.id desc limit 1),\n          ''appeal_reason'', (select appeal.reason from hr.deduction_appeals appeal\n             where appeal.adjustment_id = a.id\n             order by appeal.created_at desc, appeal.id desc limit 1),\n          ''review_note'', a.review_note';
  if length(v_adjustments) - length(replace(v_adjustments, v_old, '')) <> length(v_old) then
    raise exception 'worker appeal guard: adjustment list shape changed';
  end if;
  execute replace(v_adjustments, v_old, v_new);
end;
$migration$;
