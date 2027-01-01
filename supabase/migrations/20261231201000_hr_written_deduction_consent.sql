-- Require employee-linked written consent before a manually entered
-- deduction can be approved or included in a payroll run.
alter table hr.adjustments
  add column if not exists written_consent_document_id uuid
    references hr.employee_documents(id) on delete restrict;

create or replace function public.admin_hr_deduction_consent_documents(p_staff_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_result jsonb;
begin
  perform hr.require_permission('hr.finance.adjust');
  if p_staff_id is null then
    raise exception 'staff member is required' using errcode = '22023';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', d.id, 'title', d.title, 'file_name', d.file_name,
    'uploaded_at', d.uploaded_at
  ) order by d.uploaded_at desc, d.id), '[]'::jsonb)
    into v_result
    from hr.employee_documents d
   where d.staff_id = p_staff_id
     and d.document_key = 'deduction_consent'
     and d.status = 'active';
  return v_result;
end;
$fn$;

revoke all on function public.admin_hr_deduction_consent_documents(uuid)
  from public, anon;
grant execute on function public.admin_hr_deduction_consent_documents(uuid)
  to authenticated;

create or replace function public.admin_hr_create_adjustment_with_consent(
  p_staff_id uuid,
  p_kind text,
  p_amount numeric,
  p_reason text,
  p_effective_date date default null,
  p_quantity numeric default null,
  p_consent_document_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_result jsonb;
  v_adjustment_id uuid;
  v_updated integer;
begin
  perform hr.require_permission('hr.finance.adjust');
  perform hr.assert_staff_access(p_staff_id);
  if p_kind = 'deduction' then
    if p_consent_document_id is null or not exists (
      select 1 from hr.employee_documents d
       where d.id = p_consent_document_id
         and d.staff_id = p_staff_id
         and d.document_key = 'deduction_consent'
         and d.status = 'active'
    ) then
      raise exception 'an active written-consent document for this employee is required'
        using errcode = '23514';
    end if;
  elsif p_consent_document_id is not null then
    raise exception 'consent documents are only accepted for deductions'
      using errcode = '22023';
  end if;

  v_result := public.admin_hr_create_adjustment(
    p_staff_id, p_kind, p_amount, p_reason, p_effective_date, p_quantity);
  v_adjustment_id := (v_result ->> 'id')::uuid;
  if p_kind = 'deduction' then
    update hr.adjustments
       set written_consent_document_id = p_consent_document_id
     where id = v_adjustment_id and staff_id = p_staff_id
       and status = 'pending' and source_type = 'manual';
    get diagnostics v_updated = row_count;
    if v_updated <> 1 then
      raise exception 'could not attach employee written-consent evidence'
        using errcode = '23514';
    end if;
    perform identity.audit(
      'hr.adjustment.written_consent_link', 'adjustment', v_adjustment_id,
      null,
      jsonb_build_object('staff_id', p_staff_id,
                         'document_id', p_consent_document_id),
      null
    );
  end if;
  return v_result || jsonb_build_object(
    'written_consent_document_id', p_consent_document_id);
end;
$fn$;

revoke all on function public.admin_hr_create_adjustment_with_consent(
  uuid, text, numeric, text, date, numeric, uuid) from public, anon;
grant execute on function public.admin_hr_create_adjustment_with_consent(
  uuid, text, numeric, text, date, numeric, uuid) to authenticated;

create or replace function hr.require_manual_deduction_consent()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.status = 'approved'
     and new.kind = 'deduction'
     and new.source_type = 'manual'
     and not exists (
       select 1 from hr.employee_documents d
        where d.id = new.written_consent_document_id
          and d.staff_id = new.staff_id
          and d.document_key = 'deduction_consent'
          and d.status in ('active', 'superseded')
     ) then
    raise exception 'manual deduction needs the employee active written-consent document'
      using errcode = '23514';
  end if;
  return new;
end;
$fn$;

drop trigger if exists tr_hr_adjustment_written_consent on hr.adjustments;
create trigger tr_hr_adjustment_written_consent
before insert or update of status, written_consent_document_id, staff_id, kind
on hr.adjustments
for each row execute function hr.require_manual_deduction_consent();
revoke all on function hr.require_manual_deduction_consent()
  from public, anon, authenticated;

-- Historical approved manual deductions without a live consent document are
-- excluded from generation and remain visible in the preview as exceptions.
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
  v_preview_target := coalesce(
    to_regprocedure(
      'public.admin_hr_preview_payroll_legacy_employment_gap(integer,integer)'),
    to_regprocedure('public.admin_hr_preview_payroll(integer,integer)')
  );
  if v_preview_target is null then
    raise exception 'written-consent guard: payroll preview function is missing';
  end if;
  v_preview := pg_get_functiondef(v_preview_target);
  v_adjustments := pg_get_functiondef(
    'public.admin_hr_adjustments(text,uuid,text,integer)'::regprocedure);

  v_old := E'      if v_adj.kind = ''deduction'' then';
  v_new := E'      if v_adj.kind = ''deduction''\n         and v_adj.source_type = ''manual''\n         and not exists (select 1 from hr.employee_documents d\n                          where d.id = v_adj.written_consent_document_id\n                            and d.staff_id = v_adj.staff_id\n                            and d.document_key = ''deduction_consent''\n                            and d.status in (''active'', ''superseded'')) then\n        perform identity.audit(\n          ''hr.payroll.claim_suspended'', ''adjustment'', v_adj.id, null,\n          jsonb_build_object(''reason'', ''written consent document missing or inactive''), null);\n        continue;\n      end if;\n      if v_adj.kind = ''deduction'' then';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'written-consent guard: payroll deduction loop changed';
  end if;
  v_generate := replace(v_generate, v_old, v_new);
  execute v_generate;

  v_old := E'      if v_adj_row.kind = ''deduction'' then';
  v_new := E'      if v_adj_row.kind = ''deduction''\n         and v_adj_row.source_type = ''manual''\n         and not exists (select 1 from hr.employee_documents d\n                          where d.id = v_adj_row.written_consent_document_id\n                            and d.staff_id = v_adj_row.staff_id\n                            and d.document_key = ''deduction_consent''\n                            and d.status in (''active'', ''superseded'')) then\n        v_lines := v_lines || jsonb_build_object(\n          ''kind'', ''deduction'', ''state'', ''consent_required'',\n          ''label'', left(v_adj_row.reason, 120), ''amount'', v_adj_row.amount);\n        continue;\n      end if;\n      if v_adj_row.kind = ''deduction'' then';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'written-consent guard: payroll preview deduction loop changed';
  end if;
  v_preview := replace(v_preview, v_old, v_new);
  execute v_preview;

  v_old := E'          ''review_note'', a.review_note,';
  v_new := E'          ''written_consent_document_id'', a.written_consent_document_id,\n          ''written_consent_document_title'', (select d.title from hr.employee_documents d\n             where d.id = a.written_consent_document_id and d.staff_id = a.staff_id\n               and d.document_key = ''deduction_consent'' and d.status in (''active'', ''superseded'')),\n          ''review_note'', a.review_note,';
  if length(v_adjustments) - length(replace(v_adjustments, v_old, '')) <> length(v_old) then
    raise exception 'written-consent guard: adjustment listing changed';
  end if;
  v_adjustments := replace(v_adjustments, v_old, v_new);
  execute v_adjustments;
end;
$migration$;
