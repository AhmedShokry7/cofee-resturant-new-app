-- Let an authenticated worker confirm receipt of the Article 91 notice in
-- their private self-service view. Receipt is not agreement with the charge.
alter table hr.cashier_discrepancies
  add column worker_notice_acknowledged_at timestamptz,
  add column worker_notice_acknowledged_by uuid
    references identity.staff_members(id) on delete set null,
  add constraint ck_hr_worker_notice_acknowledgement_pair check (
    (worker_notice_acknowledged_at is null and worker_notice_acknowledged_by is null)
    or (worker_notice_acknowledged_at is not null and worker_notice_acknowledged_by is not null)
  );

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

create or replace function public.hr_acknowledge_my_article91_notice(
  p_discrepancy_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_staff uuid := hr.my_staff_id();
  v_notice hr.cashier_discrepancies%rowtype;
begin
  if v_staff is null then
    raise exception 'active employee profile required' using errcode = '42501';
  end if;
  select * into v_notice
    from hr.cashier_discrepancies d
   where d.id = p_discrepancy_id
     and d.attributed_staff_id = v_staff
     and d.worker_notified_at is not null
   for update;
  if not found then
    raise exception 'Article 91 notice not found for the current employee'
      using errcode = 'P0002';
  end if;
  if v_notice.worker_notice_acknowledged_at is null then
    update hr.cashier_discrepancies
       set worker_notice_acknowledged_at = now(),
           worker_notice_acknowledged_by = v_staff
     where id = v_notice.id
     returning * into v_notice;
    perform identity.audit(
      'hr.article91.notice_acknowledge', 'cashier_discrepancy', v_notice.id,
      null,
      jsonb_build_object(
        'staff_id', v_staff,
        'noticed_on', v_notice.worker_notified_at,
        'acknowledged_at', v_notice.worker_notice_acknowledged_at,
        'acknowledgement_is_receipt_only', true
      ),
      v_notice.branch_id
    );
  end if;
  return jsonb_build_object(
    'discrepancy_id', v_notice.id,
    'acknowledged_at', v_notice.worker_notice_acknowledged_at,
    'acknowledgement_is_receipt_only', true
  );
end;
$fn$;
revoke all on function public.hr_acknowledge_my_article91_notice(uuid)
  from public, anon;
grant execute on function public.hr_acknowledge_my_article91_notice(uuid)
  to authenticated;
