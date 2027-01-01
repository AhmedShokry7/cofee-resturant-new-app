begin;

insert into identity.permissions(code, name_ar, name_en, description) values
 ('hr.obligation.read', 'عرض التزامات الموظفين', 'Read employee obligations', 'View employee obligations within the staff branch scope'),
 ('hr.obligation.manage', 'إدارة التزامات الموظفين', 'Manage employee obligations', 'Record and update employee obligations within the staff branch scope')
on conflict (code) do nothing;

insert into identity.role_permissions(role_id, permission_id)
select r.id, p.id from identity.roles r
join identity.permissions p on p.code in ('hr.obligation.read','hr.obligation.manage')
where r.code = 'manager'
on conflict do nothing;

insert into identity.role_permissions(role_id, permission_id)
select r.id, p.id from identity.roles r
join identity.permissions p on p.code = 'hr.obligation.read'
where r.code = 'branch_manager'
on conflict do nothing;

create table if not exists hr.employee_obligations (
 id uuid primary key default extensions.gen_random_uuid(),
 staff_id uuid not null references identity.staff_members(id) on delete restrict,
 obligation_kind text not null check (obligation_kind in
   ('recruitment_fee','iqama','work_permit','employer_delay_fine',
    'profession_change_fee','service_transfer_fee','exit_reentry_fee',
    'return_ticket','expat_levy','medical_insurance','passport',
    'health_certificate','contract','other')),
 cost_responsibility text not null default 'employer'
   check (cost_responsibility in ('employer','pending_review')),
 title text not null check (length(btrim(title)) between 1 and 120),
 due_on date not null,
 coverage_months integer not null default 12 check (coverage_months between 1 and 60),
 expected_amount numeric(14,2) check (expected_amount >= 0),
 confirmed_amount numeric(14,2) check (confirmed_amount >= 0),
 paid_amount numeric(14,2) check (paid_amount >= 0),
 status text not null default 'planned' check (status in
   ('planned','invoice_pending','approval_pending','payment_pending','paid','verified','cancelled')),
 invoice_reference text,
 paid_on date,
 document_id uuid references hr.employee_documents(id) on delete set null,
 note text not null default '',
 created_by uuid references identity.staff_members(id),
 updated_by uuid references identity.staff_members(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint obligation_paid_consistency check
   (status not in ('paid','verified') or (paid_on is not null and paid_amount is not null)),
 constraint obligation_verified_document check
   (status <> 'verified' or document_id is not null),
 constraint article40_employer_fee_responsibility check
   (obligation_kind not in (
      'recruitment_fee','iqama','work_permit','employer_delay_fine',
      'profession_change_fee','service_transfer_fee','exit_reentry_fee',
      'return_ticket'
    ) or cost_responsibility = 'employer')
);
create index if not exists employee_obligations_due_idx
 on hr.employee_obligations(due_on, staff_id) where status <> 'cancelled';
create index if not exists employee_obligations_staff_idx
 on hr.employee_obligations(staff_id, due_on desc);

revoke all on hr.employee_obligations from public, anon, authenticated;

create or replace function public.admin_hr_obligation_staff()
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
 perform hr.require_permission('hr.obligation.manage');
 return coalesce((select jsonb_agg(jsonb_build_object(
   'staff_id', sm.id, 'full_name', sm.full_name
 ) order by sm.full_name)
 from identity.staff_members sm
 where sm.status = 'active' and hr.can_access_staff(sm.id)
   and exists (select 1 from identity.staff_roles sr
     join core.branches b on b.id = sr.branch_id
     where sr.staff_id = sm.id and b.is_active
       and identity.can_manage_branch(b.id))
 ), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_hr_employee_obligations(
 p_from date default null, p_to date default null, p_staff_id uuid default null
) returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
 perform hr.require_permission('hr.obligation.read');
 if p_staff_id is not null and not hr.can_access_staff(p_staff_id) then
   raise exception 'employee outside branch scope' using errcode = '42501';
 end if;
 return coalesce((
   select jsonb_agg(jsonb_build_object(
     'id', o.id, 'staff_id', o.staff_id, 'staff_name', sm.full_name,
     'obligation_kind', o.obligation_kind, 'title', o.title,
     'cost_responsibility', o.cost_responsibility,
     'due_on', o.due_on, 'coverage_months', o.coverage_months,
     'expected_amount', o.expected_amount,
     'confirmed_amount', o.confirmed_amount, 'paid_amount', o.paid_amount,
     'status', o.status, 'invoice_reference', o.invoice_reference,
     'paid_on', o.paid_on, 'document_id', o.document_id, 'note', o.note
   ) order by o.due_on, sm.full_name)
   from hr.employee_obligations o
   join identity.staff_members sm on sm.id = o.staff_id
   where hr.can_access_staff(o.staff_id)
     and (p_staff_id is null or o.staff_id = p_staff_id)
     and (p_from is null or o.due_on >= p_from)
     and (p_to is null or o.due_on <= p_to)
 ), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_hr_save_employee_obligation(
 p_id uuid, p_staff_id uuid, p_kind text, p_title text, p_due_on date,
 p_expected_amount numeric default null, p_confirmed_amount numeric default null,
 p_paid_amount numeric default null, p_status text default 'planned',
 p_invoice_reference text default null, p_paid_on date default null,
 p_document_id uuid default null, p_note text default '',
 p_coverage_months integer default 12,
 p_cost_responsibility text default 'employer'
) returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_id uuid; v_existing uuid;
begin
 v_actor := hr.require_permission('hr.obligation.manage');
 perform hr.assert_staff_access(p_staff_id);
 if not exists (
   select 1 from identity.staff_roles sr
   join core.branches b on b.id = sr.branch_id
   where sr.staff_id = p_staff_id and b.is_active
     and identity.can_manage_branch(b.id)
 ) then raise exception 'employee outside manageable branch' using errcode = '42501';
 end if;
 if p_id is not null then
   select staff_id into v_existing from hr.employee_obligations where id = p_id for update;
   if not found then raise exception 'obligation not found' using errcode = 'P0002'; end if;
   if v_existing <> p_staff_id then raise exception 'employee cannot be changed' using errcode = '42501'; end if;
 end if;
 if p_document_id is not null and not exists (
   select 1 from hr.employee_documents d
   where d.id = p_document_id and d.staff_id = p_staff_id and d.status = 'active'
 ) then raise exception 'document must belong to employee' using errcode = '23514';
 end if;
 insert into hr.employee_obligations(
   id, staff_id, obligation_kind, title, due_on, coverage_months, expected_amount,
   confirmed_amount, paid_amount, status, cost_responsibility, invoice_reference, paid_on,
   document_id, note, created_by, updated_by
 ) values (
   coalesce(p_id, extensions.gen_random_uuid()), p_staff_id, p_kind,
   btrim(p_title), p_due_on, p_coverage_months, p_expected_amount, p_confirmed_amount,
   p_paid_amount, p_status, p_cost_responsibility,
   nullif(btrim(p_invoice_reference), ''),
   p_paid_on, p_document_id, left(coalesce(p_note,''),1000), v_actor, v_actor
 ) on conflict (id) do update set
   obligation_kind = excluded.obligation_kind, title = excluded.title,
   due_on = excluded.due_on, coverage_months = excluded.coverage_months,
   expected_amount = excluded.expected_amount,
   confirmed_amount = excluded.confirmed_amount, paid_amount = excluded.paid_amount,
   status = excluded.status, cost_responsibility = excluded.cost_responsibility,
   invoice_reference = excluded.invoice_reference,
   paid_on = excluded.paid_on, document_id = excluded.document_id,
   note = excluded.note, updated_by = v_actor, updated_at = now()
 returning id into v_id;
 perform identity.audit('hr.obligation.save','employee_obligation',v_id,null,
   jsonb_build_object('staff_id',p_staff_id,'kind',p_kind,'due_on',p_due_on,'status',p_status),null);
 return v_id;
end;
$fn$;

revoke all on function public.admin_hr_employee_obligations(date,date,uuid) from public, anon;
grant execute on function public.admin_hr_employee_obligations(date,date,uuid) to authenticated;
revoke all on function public.admin_hr_obligation_staff() from public, anon;
grant execute on function public.admin_hr_obligation_staff() to authenticated;
revoke all on function public.admin_hr_save_employee_obligation(uuid,uuid,text,text,date,numeric,numeric,numeric,text,text,date,uuid,text,integer,text) from public, anon;
grant execute on function public.admin_hr_save_employee_obligation(uuid,uuid,text,text,date,numeric,numeric,numeric,text,text,date,uuid,text,integer,text) to authenticated;
notify pgrst, 'reload schema';
commit;
