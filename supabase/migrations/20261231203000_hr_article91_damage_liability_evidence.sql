-- A cashier discrepancy is not, by itself, proof that a worker caused a loss.
-- Keep the Article 91 basis and evidence in the restricted HR discrepancy row.
alter table hr.cashier_discrepancies
  add column if not exists liability_basis text,
  add column if not exists liability_evidence text not null default '',
  add column if not exists liability_document_id uuid
    references hr.employee_documents(id) on delete restrict,
  add column if not exists third_party_fault boolean,
  add column if not exists force_majeure boolean,
  add column if not exists liability_assessed_by uuid
    references identity.staff_members(id) on delete set null,
  add column if not exists liability_assessed_at timestamptz,
  add column if not exists worker_notified_at date;

alter table hr.cashier_discrepancies
  add constraint ck_hr_discrepancy_liability_basis
  check (liability_basis is null or liability_basis in
    ('worker_negligence','instruction_violation'));

-- Dedicated RPC records the reviewer's evidentiary basis and employee notice
-- before delegating to the established discrepancy approval workflow.
create or replace function public.admin_hr_review_discrepancy_article91(
  p_discrepancy_id uuid,
  p_note text,
  p_evidence text,
  p_deduction_amount numeric,
  p_liability_document_id uuid,
  p_liability_basis text,
  p_third_party_fault boolean,
  p_force_majeure boolean,
  p_worker_notified_at date
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_d hr.cashier_discrepancies%rowtype;
  v_basis text := lower(btrim(coalesce(p_liability_basis, '')));
  v_evidence text := left(btrim(coalesce(p_evidence, '')), 2000);
  v_notice date := p_worker_notified_at;
  v_result jsonb;
begin
  v_me := hr.require_permission('hr.finance.adjust');
  select * into v_d
    from hr.cashier_discrepancies d
   where d.id = p_discrepancy_id
   for update;
  if not found then
    raise exception 'discrepancy not found' using errcode = 'P0002';
  end if;
  if not identity.can_manage_branch(v_d.branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if v_d.status <> 'confirmed' then
    raise exception 'confirm the discrepancy before approving a deduction'
      using errcode = '23514';
  end if;
  if v_d.attributed_staff_id is null then
    raise exception 'name the attributed employee before recording liability'
      using errcode = '23514';
  end if;
  perform hr.assert_staff_access(v_d.attributed_staff_id);
  if v_d.signed_variance >= 0 then
    raise exception 'a positive cash variance is not a worker loss'
      using errcode = '23514';
  end if;
  if v_basis not in ('worker_negligence','instruction_violation') then
    raise exception 'select a documented worker-fault basis'
      using errcode = '22023';
  end if;
  if p_third_party_fault is distinct from false
     or p_force_majeure is distinct from false then
    raise exception 'third-party fault and force majeure cannot be charged to the worker'
      using errcode = '23514';
  end if;
  if v_evidence = '' then
    raise exception 'record the evidence supporting worker responsibility'
      using errcode = '22023';
  end if;
  if p_liability_document_id is null or not exists (
    select 1 from hr.employee_documents doc
     where doc.id = p_liability_document_id
       and doc.staff_id = v_d.attributed_staff_id
       and doc.document_key = 'damage_evidence'
       and doc.status = 'active'
  ) then
    raise exception 'attach an active incident-evidence document for the attributed employee'
      using errcode = '22023';
  end if;
  if v_notice is null or v_notice > current_date
     or v_notice < v_d.created_at::date then
    raise exception 'record a valid employee notification date'
      using errcode = '22023';
  end if;

  update hr.cashier_discrepancies
     set liability_basis = v_basis,
         liability_evidence = v_evidence,
         liability_document_id = p_liability_document_id,
         third_party_fault = false,
         force_majeure = false,
         liability_assessed_by = v_me,
         liability_assessed_at = now(),
         worker_notified_at = v_notice
   where id = v_d.id;

  v_result := public.admin_hr_review_discrepancy(
    v_d.id, 'deduct', p_note, null, null, p_deduction_amount);
  return v_result || jsonb_build_object(
    'article_91_basis', v_basis,
    'liability_document_id', p_liability_document_id,
    'worker_notified_at', v_notice,
    'worker_notice_recorded', true);
end;
$fn$;

revoke all on function public.admin_hr_review_discrepancy_article91(
  uuid,text,text,numeric,uuid,text,boolean,boolean,date)
  from public, anon;
grant execute on function public.admin_hr_review_discrepancy_article91(
  uuid,text,text,numeric,uuid,text,boolean,boolean,date)
  to authenticated;

create or replace function public.admin_hr_damage_evidence_documents(p_staff_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  perform hr.require_permission('hr.finance.adjust');
  perform hr.assert_staff_access(p_staff_id);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', doc.id, 'title', doc.title, 'file_name', doc.file_name,
      'uploaded_at', doc.uploaded_at
    ) order by doc.uploaded_at desc, doc.id)
      from hr.employee_documents doc
     where doc.staff_id = p_staff_id
       and doc.document_key = 'damage_evidence'
       and doc.status = 'active'
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_damage_evidence_documents(uuid)
  from public, anon;
grant execute on function public.admin_hr_damage_evidence_documents(uuid)
  to authenticated;

-- Protect the old RPC too. Direct callers cannot skip the new evidence gate.
do $migration$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  v_def := pg_get_functiondef(
    'public.admin_hr_review_discrepancy(uuid,text,text,text,uuid,numeric)'::regprocedure);
  v_old := 'if not coalesce(v_settings.cashier_deduction_allowed, false) then';
  v_new := E'if v_d.signed_variance >= 0\n       or v_d.liability_basis is null\n       or v_d.liability_evidence = ''''\n       or v_d.liability_document_id is null\n       or v_d.third_party_fault is distinct from false\n       or v_d.force_majeure is distinct from false\n       or v_d.liability_assessed_by is null\n       or v_d.liability_assessed_at is null\n       or v_d.worker_notified_at is null then\n      raise exception ''Article 91 liability evidence and employee notice are required''\n        using errcode = ''23514'';\n    end if;\n    if not coalesce(v_settings.cashier_deduction_allowed, false) then';
  if length(v_def) - length(replace(v_def, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 evidence guard: discrepancy deduction branch changed';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$migration$;
