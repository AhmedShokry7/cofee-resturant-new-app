begin;

-- Retain proof of the actual worker notice separately from the employer's
-- incident evidence. A date typed into the deduction review is not delivery.
alter table hr.cashier_discrepancies
  add column worker_notice_method text,
  add column worker_notice_document_id uuid
    references hr.employee_documents(id) on delete restrict,
  add constraint ck_hr_worker_notice_delivery_pair check (
    (worker_notice_method is null and worker_notice_document_id is null)
    or (
      worker_notice_method is not null
      and length(btrim(worker_notice_method)) between 3 and 120
      and worker_notice_document_id is not null
    )
  );

create or replace function public.admin_hr_article91_notice_documents(
  p_staff_id uuid
)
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
      'id', doc.id,
      'title', doc.title,
      'file_name', doc.file_name,
      'uploaded_at', doc.uploaded_at
    ) order by doc.uploaded_at desc, doc.id)
      from hr.employee_documents doc
     where doc.staff_id = p_staff_id
       and doc.document_key = 'article91_notice_delivery'
       and doc.status = 'active'
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_article91_notice_documents(uuid)
  from public, anon;
grant execute on function public.admin_hr_article91_notice_documents(uuid)
  to authenticated;

create or replace function public.admin_hr_record_article91_notice(
  p_discrepancy_id uuid,
  p_notified_at date,
  p_delivery_method text,
  p_delivery_document_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_d hr.cashier_discrepancies%rowtype;
  v_method text := left(btrim(coalesce(p_delivery_method, '')), 120);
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
  if v_d.status <> 'confirmed'
     or v_d.signed_variance >= 0
     or v_d.attributed_staff_id is null then
    raise exception 'confirm an attributed worker loss before recording notice'
      using errcode = '23514';
  end if;
  perform hr.assert_staff_access(v_d.attributed_staff_id);
  if v_d.worker_notice_method is not null then
    raise exception 'worker notice delivery evidence is already recorded'
      using errcode = '23514';
  end if;
  if p_notified_at is null
     or p_notified_at > current_date
     or p_notified_at < v_d.created_at::date then
    raise exception 'record the actual worker notification date'
      using errcode = '22023';
  end if;
  if length(v_method) < 3 then
    raise exception 'describe the actual notice delivery method'
      using errcode = '22023';
  end if;
  if p_delivery_document_id is null or not exists (
    select 1
      from hr.employee_documents doc
     where doc.id = p_delivery_document_id
       and doc.staff_id = v_d.attributed_staff_id
       and doc.document_key = 'article91_notice_delivery'
       and doc.status = 'active'
  ) then
    raise exception 'attach active evidence of notice delivery to the employee file'
      using errcode = '22023';
  end if;

  update hr.cashier_discrepancies
     set worker_notified_at = p_notified_at,
         worker_notice_method = v_method,
         worker_notice_document_id = p_delivery_document_id
   where id = v_d.id
   returning * into v_d;
  perform identity.audit(
    'hr.article91.notice_delivery.record',
    'cashier_discrepancy',
    v_d.id,
    null,
    jsonb_build_object(
      'staff_id', v_d.attributed_staff_id,
      'notice_date', v_d.worker_notified_at,
      'delivery_method', v_d.worker_notice_method,
      'delivery_document_id', v_d.worker_notice_document_id,
      'recorded_by', v_me
    ),
    v_d.branch_id
  );
  return jsonb_build_object(
    'discrepancy_id', v_d.id,
    'worker_notified_at', v_d.worker_notified_at,
    'worker_notice_method', v_d.worker_notice_method,
    'notice_delivery_recorded', true
  );
end;
$fn$;
revoke all on function public.admin_hr_record_article91_notice(uuid,date,text,uuid)
  from public, anon;
grant execute on function public.admin_hr_record_article91_notice(uuid,date,text,uuid)
  to authenticated;

-- The existing Article 91 wrapper and legacy direct deduction RPC both stay
-- callable for compatibility, but cannot deduct without this recorded proof.
do $migration$
declare
  v_definition text := pg_get_functiondef(
    'public.admin_hr_review_discrepancy(uuid,text,text,text,uuid,numeric)'::regprocedure
  );
  v_old text := 'or v_d.worker_notified_at is null then';
  v_new text := $guard$
       or v_d.worker_notified_at is null
       or v_d.worker_notice_method is null
       or v_d.worker_notice_document_id is null
       or not exists (
         select 1 from hr.employee_documents notice_doc
          where notice_doc.id = v_d.worker_notice_document_id
            and notice_doc.staff_id = v_d.attributed_staff_id
            and notice_doc.document_key = 'article91_notice_delivery'
            and notice_doc.status = 'active'
       ) then$guard$;
begin
  if length(v_definition) - length(replace(v_definition, v_old, ''))
       <> length(v_old) then
    raise exception 'Article 91 delivery guard: deduction function changed';
  end if;
  execute replace(v_definition, v_old, v_new);
end;
$migration$;

-- Show the employee how the employer recorded delivery without exposing the
-- private evidence file or making acknowledgement a condition of their rights.
create or replace function public.hr_my_article91_notices()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_staff uuid := hr.my_staff_id();
begin
  if v_staff is null then
    raise exception 'active employee profile required' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'discrepancy_id', d.id,
      'branch_id', d.branch_id,
      'branch_name_ar', b.name_ar,
      'branch_name_en', b.name_en,
      'noticed_on', d.worker_notified_at,
      'delivery_method', d.worker_notice_method,
      'variance_amount', abs(d.signed_variance),
      'liability_basis', d.liability_basis,
      'liability_evidence', d.liability_evidence,
      'acknowledged_at', d.worker_notice_acknowledged_at,
      'status', d.status
    ) order by d.worker_notified_at desc, d.id)
      from hr.cashier_discrepancies d
      join core.branches b on b.id = d.branch_id
     where d.attributed_staff_id = v_staff
       and d.worker_notified_at is not null
   ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.hr_my_article91_notices() from public, anon;
grant execute on function public.hr_my_article91_notices() to authenticated;

comment on function public.admin_hr_record_article91_notice(uuid,date,text,uuid) is
  'Records actual Article 91 notice date, delivery method and private employee-file evidence. Does not calculate the worker grievance deadline.';
notify pgrst, 'reload schema';
commit;
