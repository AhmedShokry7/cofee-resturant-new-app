-- Track Article 91 Labor Court outcomes and the seven-calendar-day repayment
-- obligation. Payments are recorded as externally completed transfers; this
-- migration never moves money.
create table hr.deduction_court_judgments (
  id uuid primary key default extensions.gen_random_uuid(),
  adjustment_id uuid not null unique
    references hr.adjustments(id) on delete restrict,
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  judgment_date date not null,
  employer_award_amount numeric(12,2) not null check (employer_award_amount >= 0),
  amount_withheld numeric(12,2) not null check (amount_withheld >= 0),
  refund_due_amount numeric(12,2) not null check (refund_due_amount >= 0),
  judgment_document_id uuid not null
    references hr.employee_documents(id) on delete restrict,
  recorded_by uuid not null references identity.staff_members(id) on delete restrict,
  recorded_at timestamptz not null default now(),
  note text not null check (btrim(note) <> ''),
  constraint ck_hr_court_refund_math check (
    refund_due_amount = greatest(0, amount_withheld - employer_award_amount)
  )
);
create index ix_hr_deduction_court_judgments_staff
  on hr.deduction_court_judgments(staff_id, judgment_date desc);
alter table hr.deduction_court_judgments enable row level security;
revoke all on hr.deduction_court_judgments from public, anon, authenticated;
grant all on hr.deduction_court_judgments to service_role;

create table hr.deduction_refund_payments (
  id uuid primary key default extensions.gen_random_uuid(),
  judgment_id uuid not null
    references hr.deduction_court_judgments(id) on delete restrict,
  amount numeric(12,2) not null check (amount > 0),
  paid_on date not null,
  payment_document_id uuid not null
    references hr.employee_documents(id) on delete restrict,
  recorded_by uuid not null references identity.staff_members(id) on delete restrict,
  recorded_at timestamptz not null default now(),
  note text not null default '' check (length(note) <= 500)
);
create index ix_hr_deduction_refund_payments_judgment
  on hr.deduction_refund_payments(judgment_id, paid_on, id);
alter table hr.deduction_refund_payments enable row level security;
revoke all on hr.deduction_refund_payments from public, anon, authenticated;
grant all on hr.deduction_refund_payments to service_role;

alter table hr.deduction_appeals
  drop constraint ck_hr_deduction_appeal_review;
alter table hr.deduction_appeals
  drop constraint deduction_appeals_status_check;
alter table hr.deduction_appeals
  add constraint deduction_appeals_status_check
  check (status in ('pending_review','worker_withdrew','employer_upheld','court_decided'));
alter table hr.deduction_appeals
  add constraint ck_hr_deduction_appeal_review check (
    (status = 'pending_review' and reviewed_at is null)
    or (status <> 'pending_review' and reviewed_at is not null)
  );

create or replace function hr.assert_court_damage_payroll_limit(p_run_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  -- Serialize payroll approval/payment against a court judgment being recorded
  -- for the same source adjustment.
  perform adjustment.id
    from hr.adjustments adjustment
    join hr.payroll_line_items line on line.source_id = adjustment.id
   where line.payroll_run_id = p_run_id
     and line.source_type = 'adjustment'
     and line.kind = 'deduction'
     and line.category = 'cashier_shortage'
   for update of adjustment;

  if exists (
    select 1
      from hr.payroll_line_items current_line
      join hr.deduction_court_judgments judgment
        on judgment.adjustment_id = current_line.source_id
     where current_line.payroll_run_id = p_run_id
       and current_line.source_type = 'adjustment'
       and current_line.kind = 'deduction'
       and current_line.category = 'cashier_shortage'
       and coalesce((
         select sum(prior_line.amount)
           from hr.payroll_line_items prior_line
           join hr.payroll_runs prior_run on prior_run.id = prior_line.payroll_run_id
          where prior_line.source_type = 'adjustment'
            and prior_line.source_id = current_line.source_id
            and prior_line.kind = 'deduction'
            and prior_line.category = 'cashier_shortage'
            and prior_run.status = 'paid'
            and prior_run.id <> p_run_id
       ), 0) + current_line.amount > judgment.employer_award_amount
  ) then
    raise exception 'cashier damage deduction exceeds the Labor Court award; regenerate payroll'
      using errcode = '23514';
  end if;
end;
$fn$;
revoke all on function hr.assert_court_damage_payroll_limit(uuid)
  from public, anon, authenticated;

do $migration$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  v_def := pg_get_functiondef('public.admin_hr_approve_payroll(uuid,text)'::regprocedure);
  v_old := 'update hr.payroll_runs';
  v_new := E'perform hr.assert_court_damage_payroll_limit(v_run.id);\n\n  update hr.payroll_runs';
  if length(v_def) - length(replace(v_def, v_old, '')) <> length(v_old) then
    raise exception 'court award guard: payroll approval function shape changed';
  end if;
  execute replace(v_def, v_old, v_new);

  v_def := pg_get_functiondef('public.admin_hr_pay_payroll(uuid,text)'::regprocedure);
  v_old := 'update hr.payroll_runs';
  v_new := E'perform hr.assert_court_damage_payroll_limit(v_run.id);\n\n  update hr.payroll_runs';
  if length(v_def) - length(replace(v_def, v_old, '')) <> length(v_old) then
    raise exception 'court award guard: payroll payment function shape changed';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$migration$;

create or replace function public.admin_hr_record_damage_court_judgment(
  p_adjustment_id uuid,
  p_judgment_date date,
  p_employer_award_amount numeric,
  p_judgment_document_id uuid,
  p_note text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_adjustment hr.adjustments%rowtype;
  v_branch uuid;
  v_discrepancy_status text;
  v_withheld numeric(12,2);
  v_award numeric(12,2) := round(coalesce(p_employer_award_amount, -1), 2);
  v_note text := left(btrim(coalesce(p_note, '')), 1000);
  v_judgment uuid;
  v_refund numeric(12,2);
  v_remaining numeric(12,2);
begin
  v_me := hr.require_permission('hr.finance.adjust');
  if p_judgment_date is null or p_judgment_date > current_date or v_award < 0 then
    raise exception 'enter a valid judgment date and non-negative awarded amount'
      using errcode = '22023';
  end if;
  if v_note = '' then
    raise exception 'record the court outcome reference or note' using errcode = '22023';
  end if;
  select * into v_adjustment
    from hr.adjustments a
   where a.id = p_adjustment_id
     and a.kind = 'deduction'
     and a.source_type = 'cashier_discrepancy'
   for update;
  if not found then
    raise exception 'cashier damage deduction not found' using errcode = 'P0002';
  end if;
  perform hr.assert_staff_access(v_adjustment.staff_id);
  select d.branch_id, d.status into v_branch, v_discrepancy_status
    from hr.cashier_discrepancies d where d.id = v_adjustment.source_id;
  if v_branch is null or not identity.can_manage_branch(v_branch) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if v_discrepancy_status <> 'deduction_approved' then
    raise exception 'court outcome can be linked only to an approved Article 91 deduction'
      using errcode = '23514';
  end if;
  if exists (select 1 from hr.deduction_court_judgments j where j.adjustment_id = v_adjustment.id) then
    raise exception 'a court judgment is already recorded for this deduction'
      using errcode = '23505';
  end if;
  if not exists (
    select 1 from hr.employee_documents d
     where d.id = p_judgment_document_id
       and d.staff_id = v_adjustment.staff_id
       and d.document_key = 'labor_court_judgment'
       and d.status = 'active'
  ) then
    raise exception 'attach an active Labor Court judgment document for this employee'
      using errcode = '23514';
  end if;

  if exists (
    select 1 from hr.payroll_runs run
     where run.id = v_adjustment.payroll_run_id
       and run.status = 'paid'
       and not exists (
         select 1 from hr.payroll_line_items line
          where line.payroll_run_id = run.id
            and line.source_type = 'adjustment'
            and line.source_id = v_adjustment.id
            and line.kind = 'deduction'
            and line.category = 'cashier_shortage'
       )
  ) then
    raise exception 'the paid damage deduction is not linked to an auditable payroll line; reconcile it before recording the judgment'
      using errcode = '23514';
  end if;

  select coalesce(sum(line.amount), 0)::numeric(12,2)
    into v_withheld
    from hr.payroll_line_items line
    join hr.payroll_runs run on run.id = line.payroll_run_id
   where line.source_type = 'adjustment'
     and line.source_id = v_adjustment.id
     and line.kind = 'deduction'
     and line.category = 'cashier_shortage'
     and run.status = 'paid';
  v_refund := greatest(0, v_withheld - v_award);

  insert into hr.deduction_court_judgments(
    adjustment_id, staff_id, judgment_date, employer_award_amount,
    amount_withheld, refund_due_amount, judgment_document_id, recorded_by, note
  ) values (
    v_adjustment.id, v_adjustment.staff_id, p_judgment_date, v_award,
    v_withheld, v_refund, p_judgment_document_id, v_me, v_note
  ) returning id into v_judgment;

  v_remaining := least(v_adjustment.amount, greatest(0, v_award - v_withheld));
  if v_remaining = 0 then
    update hr.adjustments set status = 'reversed', updated_at = now()
     where id = v_adjustment.id and status = 'approved';
  elsif v_remaining < v_adjustment.amount and v_adjustment.status = 'approved' then
    update hr.adjustments set amount = v_remaining, updated_at = now()
     where id = v_adjustment.id;
  end if;

  update hr.deduction_appeals
     set status = 'court_decided', reviewed_by = v_me,
         reviewed_at = now(), review_note = left('Labor Court judgment recorded: ' || v_note, 1000)
   where adjustment_id = v_adjustment.id and status = 'pending_review';

  perform identity.audit(
    'hr.deduction.court_judgment', 'adjustment', v_adjustment.id, null,
    jsonb_build_object(
      'judgment_id', v_judgment, 'judgment_date', p_judgment_date,
      'employer_award_amount', v_award, 'amount_withheld', v_withheld,
      'refund_due_amount', v_refund, 'refund_deadline', p_judgment_date + 7,
      'document_id', p_judgment_document_id
    ), v_branch
  );
  return jsonb_build_object(
    'id', v_judgment, 'judgment_date', p_judgment_date,
    'employer_award_amount', v_award, 'amount_withheld', v_withheld,
    'refund_due_amount', v_refund, 'refund_deadline', p_judgment_date + 7
  );
end;
$fn$;
revoke all on function public.admin_hr_record_damage_court_judgment(uuid,date,numeric,uuid,text)
  from public, anon;
grant execute on function public.admin_hr_record_damage_court_judgment(uuid,date,numeric,uuid,text)
  to authenticated;

create or replace function public.admin_hr_record_damage_refund_payment(
  p_judgment_id uuid,
  p_amount numeric,
  p_paid_on date,
  p_payment_document_id uuid,
  p_note text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_judgment hr.deduction_court_judgments%rowtype;
  v_branch uuid;
  v_amount numeric(12,2) := round(coalesce(p_amount, 0), 2);
  v_paid numeric(12,2);
  v_payment uuid;
begin
  v_me := hr.require_permission('hr.finance.adjust');
  select * into v_judgment
    from hr.deduction_court_judgments j
   where j.id = p_judgment_id for update;
  if not found then raise exception 'court judgment not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_judgment.staff_id);
  select d.branch_id into v_branch
    from hr.adjustments a join hr.cashier_discrepancies d on d.id = a.source_id
   where a.id = v_judgment.adjustment_id;
  if v_branch is null or not identity.can_manage_branch(v_branch) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if v_amount <= 0 or p_paid_on is null or p_paid_on > current_date
     or p_paid_on < v_judgment.judgment_date then
    raise exception 'enter a positive refund and a valid payment date' using errcode = '22023';
  end if;
  if not exists (
    select 1 from hr.employee_documents d
     where d.id = p_payment_document_id
       and d.staff_id = v_judgment.staff_id
       and d.document_key = 'deduction_refund_payment'
       and d.status = 'active'
  ) then
    raise exception 'attach an active refund payment proof for this employee' using errcode = '23514';
  end if;
  select coalesce(sum(p.amount), 0)::numeric(12,2) into v_paid
    from hr.deduction_refund_payments p where p.judgment_id = v_judgment.id;
  if v_paid + v_amount > v_judgment.refund_due_amount then
    raise exception 'refund payment exceeds the court-ordered amount still due' using errcode = '23514';
  end if;
  insert into hr.deduction_refund_payments(
    judgment_id, amount, paid_on, payment_document_id, recorded_by, note
  ) values (
    v_judgment.id, v_amount, p_paid_on, p_payment_document_id, v_me,
    left(btrim(coalesce(p_note, '')), 500)
  ) returning id into v_payment;
  perform identity.audit(
    'hr.deduction.court_refund_paid', 'adjustment', v_judgment.adjustment_id, null,
    jsonb_build_object('payment_id',v_payment,'amount',v_amount,'paid_on',p_paid_on,
      'judgment_id',v_judgment.id,'document_id',p_payment_document_id), v_branch);
  return jsonb_build_object(
    'payment_id', v_payment, 'amount_paid', v_amount,
    'paid_total', v_paid + v_amount,
    'outstanding', v_judgment.refund_due_amount - v_paid - v_amount,
    'refund_deadline', v_judgment.judgment_date + 7
  );
end;
$fn$;
revoke all on function public.admin_hr_record_damage_refund_payment(uuid,numeric,date,uuid,text)
  from public, anon;
grant execute on function public.admin_hr_record_damage_refund_payment(uuid,numeric,date,uuid,text)
  to authenticated;

create or replace function public.admin_hr_court_judgment_documents(p_staff_id uuid)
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
    select jsonb_agg(jsonb_build_object('id',d.id,'title',d.title,'file_name',d.file_name)
      order by d.uploaded_at desc,d.id)
      from hr.employee_documents d
     where d.staff_id = p_staff_id and d.document_key = 'labor_court_judgment' and d.status = 'active'
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_court_judgment_documents(uuid) from public, anon;
grant execute on function public.admin_hr_court_judgment_documents(uuid) to authenticated;

create or replace function public.admin_hr_refund_payment_documents(p_staff_id uuid)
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
    select jsonb_agg(jsonb_build_object('id',d.id,'title',d.title,'file_name',d.file_name)
      order by d.uploaded_at desc,d.id)
      from hr.employee_documents d
     where d.staff_id = p_staff_id and d.document_key = 'deduction_refund_payment' and d.status = 'active'
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_refund_payment_documents(uuid) from public, anon;
grant execute on function public.admin_hr_refund_payment_documents(uuid) to authenticated;

-- Expose court result and running refund balance only through the existing
-- permission-checked adjustment RPC.
do $migration$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  v_def := pg_get_functiondef('public.admin_hr_adjustments(text,uuid,text,integer)'::regprocedure);
  v_old := '''appeal_reason'', (select appeal.reason from hr.deduction_appeals appeal
             where appeal.adjustment_id = a.id
             order by appeal.created_at desc, appeal.id desc limit 1),
          ''review_note'', a.review_note';
  v_new := E'''appeal_reason'', (select appeal.reason from hr.deduction_appeals appeal
             where appeal.adjustment_id = a.id
             order by appeal.created_at desc, appeal.id desc limit 1),
          ''court_judgment_id'', (select judgment.id from hr.deduction_court_judgments judgment where judgment.adjustment_id = a.id),
          ''court_judgment_date'', (select judgment.judgment_date from hr.deduction_court_judgments judgment where judgment.adjustment_id = a.id),
          ''court_award_amount'', (select judgment.employer_award_amount from hr.deduction_court_judgments judgment where judgment.adjustment_id = a.id),
          ''court_amount_withheld'', (select judgment.amount_withheld from hr.deduction_court_judgments judgment where judgment.adjustment_id = a.id),
          ''court_refund_due'', (select judgment.refund_due_amount from hr.deduction_court_judgments judgment where judgment.adjustment_id = a.id),
          ''court_refund_paid'', (select coalesce(sum(payment.amount),0) from hr.deduction_refund_payments payment join hr.deduction_court_judgments judgment on judgment.id = payment.judgment_id where judgment.adjustment_id = a.id),
          ''court_refund_deadline'', (select judgment.judgment_date + 7 from hr.deduction_court_judgments judgment where judgment.adjustment_id = a.id),
          ''court_refund_overdue'', (select judgment.refund_due_amount > coalesce((select sum(payment.amount) from hr.deduction_refund_payments payment where payment.judgment_id = judgment.id),0) and current_date > judgment.judgment_date + 7 from hr.deduction_court_judgments judgment where judgment.adjustment_id = a.id),
          ''court_judgment_note'', (select judgment.note from hr.deduction_court_judgments judgment where judgment.adjustment_id = a.id),
          ''review_note'', a.review_note';
  if length(v_def) - length(replace(v_def, v_old, '')) <> length(v_old) then
    raise exception 'court judgment fields: adjustment RPC shape changed';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$migration$;

create or replace function public.hr_my_damage_court_refunds()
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
      'adjustment_id', j.adjustment_id,
      'judgment_date', j.judgment_date,
      'employer_award_amount', j.employer_award_amount,
      'amount_withheld', j.amount_withheld,
      'refund_due_amount', j.refund_due_amount,
      'refund_paid_amount', coalesce((
        select sum(payment.amount) from hr.deduction_refund_payments payment
         where payment.judgment_id = j.id
      ),0),
      'refund_deadline', j.judgment_date + 7,
      'refund_overdue', j.refund_due_amount > coalesce((
        select sum(payment.amount) from hr.deduction_refund_payments payment
         where payment.judgment_id = j.id
      ),0) and current_date > j.judgment_date + 7
    ) order by j.judgment_date desc, j.id)
      from hr.deduction_court_judgments j
     where j.staff_id = v_staff
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.hr_my_damage_court_refunds() from public, anon;
grant execute on function public.hr_my_damage_court_refunds() to authenticated;
