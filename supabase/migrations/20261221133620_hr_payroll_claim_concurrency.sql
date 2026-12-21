-- HR payroll claim concurrency and preview consistency.
-- Serializes same-period generation, locks shared adjustment/advance sources,
-- prevents an unsettled advance installment from entering two open runs, and
-- keeps a run's preview inclusive of adjustments already claimed by that run.
-- No company-specific proration or statutory policy is introduced here.

CREATE OR REPLACE FUNCTION public.admin_hr_generate_payroll(p_period_year integer, p_period_month integer, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
as $fn$declare
  v_me               uuid;
  v_run              hr.payroll_runs%rowtype;
  v_settings         hr.settings%rowtype;
  v_start            date;
  v_period_end       date;
  v_staff            record;
  v_comp             hr.compensations%rowtype;
  v_metrics          record;
  v_adj              hr.adjustments%rowtype;
  v_adv              hr.salary_advances%rowtype;
  v_unpaid           numeric(12,2);
  v_calc_seq         integer;
  v_claimed          uuid[] := '{}';
  v_advance_ids      uuid[] := '{}';
  v_advance_amounts  numeric[] := '{}';
  v_allowances       numeric(12,2);
  v_gross            numeric(12,2);
  v_attendance       numeric(12,2);
  v_additions        numeric(12,2);
  v_other_deductions numeric(12,2);
  v_advance_total    numeric(12,2);
  v_cap              numeric(12,2);
  v_planned          numeric(12,2);
  v_advance_amount   numeric(12,2);
  v_remaining        numeric(12,2);
  v_statement_id     uuid;
  v_count            integer := 0;
  v_total_gross      numeric(14,2) := 0;
  v_total_deductions numeric(14,2) := 0;
  v_total_net        numeric(14,2) := 0;
  v_previous_status  text;
  i                  integer;
begin
  v_me := hr.require_permission('hr.payroll.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll runs answer for the whole brand and need all-branch scope'
      using errcode = '42501';
  end if;
  if p_period_year is null or p_period_year < 2000 or p_period_year > 2100 then
    raise exception 'invalid payroll year' using errcode = '22023';
  end if;
  if p_period_month is null or p_period_month not between 1 and 12 then
    raise exception 'invalid payroll month' using errcode = '22023';
  end if;

  v_start := make_date(p_period_year, p_period_month, 1);
  v_period_end := (v_start + interval '1 month')::date - 1;
  if v_start > current_date then
    raise exception 'this payroll period has not started yet' using errcode = '22023';
  end if;

  -- Serialize first-time and repeat calculations for the same period before
  -- reading/inserting the unique payroll run row.
  perform pg_advisory_xact_lock(hashtext(
    'hr.payroll.run:' || p_period_year::text || ':' || p_period_month::text));

  select * into v_settings from hr.settings where id = 1;

  select * into v_run
    from hr.payroll_runs r
   where r.period_year = p_period_year
     and r.period_month = p_period_month
   for update;

  if found then
    if v_run.status in ('approved','paid') then
      raise exception 'this payroll period is already approved; use a correction'
        using errcode = '23514';
    end if;
    v_previous_status := v_run.status;
    if v_run.status = 'cancelled' then
      update hr.payroll_runs set status = 'draft' where id = v_run.id;
    end if;
    -- Recalculation starts from a clean slate; claims are released first so a
    -- regenerated run can pick the same adjustments again.
    delete from hr.payroll_statements where run_id = v_run.id;
    update hr.adjustments set payroll_run_id = null where payroll_run_id = v_run.id;
  else
    insert into hr.payroll_runs (period_year, period_month, note)
    values (p_period_year, p_period_month, left(btrim(coalesce(p_note, '')), 500))
    returning * into v_run;
    v_previous_status := 'draft';
  end if;

  -- Workflow step 6: every generation stamps a real calculation version so a
  -- regenerated run is distinguishable from its predecessor.
  update hr.payroll_runs
     set calc_seq = calc_seq + 1
   where id = v_run.id
   returning calc_seq into v_calc_seq;

  for v_staff in
    select sm.id as staff_id, sm.full_name
      from identity.staff_members sm
      join hr.employment_records e on e.staff_id = sm.id
     where sm.status = 'active'
       and coalesce(e.employment_status, 'active') <> 'terminated'
       and exists (
         select 1
           from hr.compensations c
          where c.staff_id = sm.id
            and c.effective_from <= v_period_end
            and (c.effective_to is null or c.effective_to >= v_start)
       )
     order by sm.full_name, sm.id
  loop
    select * into v_comp
      from hr.compensations c
     where c.staff_id = v_staff.staff_id
       and c.effective_from <= v_period_end
     order by c.effective_from desc
     limit 1;

    select * into v_metrics
      from hr.attendance_metrics_v2(v_staff.staff_id, v_start, v_period_end);

    v_allowances := round(
      v_comp.housing_allowance + v_comp.transport_allowance
      + v_comp.other_allowance, 2
    );
    v_gross := round(v_comp.basic_salary + v_allowances, 2);
    -- D1: unpaid leave days leave the absence column of the metrics and take
    -- their money from their own rate; the two never overlap.
    v_unpaid := round(
      v_metrics.unpaid_leave_days * v_settings.unpaid_leave_day_rate, 2);
    if v_unpaid > v_gross then
      v_unpaid := v_gross;
    end if;
    v_attendance := least(
      round(
        v_metrics.absence_days * v_settings.absence_day_rate
        + v_metrics.late_minutes * v_settings.late_minute_rate
        + v_metrics.early_minutes * v_settings.early_minute_rate, 2
      ),
      v_gross - v_unpaid
    );
    v_attendance := round(v_attendance + v_unpaid, 2);

    v_additions := 0;
    v_other_deductions := 0;
    v_claimed := '{}';
    v_cap := round(v_gross * v_settings.max_salary_deduction_percent / 100.0, 2);

    -- Lock each source claim before calculating additions. A different period
    -- cannot snapshot the same adjustment while this run is in progress.
    perform a.id
      from hr.adjustments a
     where a.staff_id = v_staff.staff_id
       and a.status = 'approved'
       and a.payroll_run_id is null
       and a.effective_date <= v_period_end
     order by a.effective_date, a.created_at, a.id
     for update;

    -- Load all eligible additions first so deduction eligibility and net pay
    -- do not depend on the effective-date ordering of mixed adjustments.
    select round(coalesce(sum(a.amount), 0), 2)
      into v_additions
      from hr.adjustments a
     where a.staff_id = v_staff.staff_id
       and a.status = 'approved'
       and a.payroll_run_id is null
       and a.effective_date <= v_period_end
       and a.kind <> 'deduction';

    for v_adj in
      select a.*
        from hr.adjustments a
       where a.staff_id = v_staff.staff_id
         and a.status = 'approved'
         and a.payroll_run_id is null
         and a.effective_date <= v_period_end
       order by a.effective_date, a.created_at, a.id
       for update of a
    loop
      if v_adj.kind = 'deduction' then
        if v_adj.source_type = 'cashier_discrepancy'
           and (not v_settings.cashier_deduction_allowed
                or v_adj.amount > v_cap) then
          continue;
        end if;

        -- Check the candidate before adding it. A rejected adjustment must
        -- remain unclaimed and must not change the statement's deductions.
        if round(v_other_deductions + v_adj.amount, 2)
             > round(v_gross + v_additions - v_attendance, 2) then
          perform identity.audit(
            'hr.payroll.claim_suspended',
            'adjustment', v_adj.id,
            null,
            jsonb_build_object(
              'reason', 'deduction exceeds remaining net room',
              'period', p_period_year || '-' || lpad(p_period_month::text, 2, '0'),
              'amount', v_adj.amount
            ),
            null
          );
          continue;
        end if;

        v_other_deductions := round(v_other_deductions + v_adj.amount, 2);
        if v_adj.source_type = 'cashier_discrepancy' then
          v_cap := round(v_cap - v_adj.amount, 2);
        end if;
      else
        -- Already included in the total above; this pass claims it so the
        -- corresponding payroll line item is written exactly once.
        null;
      end if;
      v_claimed := v_claimed || v_adj.id;
    end loop;

    v_remaining := round(
      v_gross + v_additions - v_attendance - v_other_deductions, 2);
    -- D3: a negative room is impossible now that every deduction claims only
    -- what fits; the excess stays approved and unclaimed for the owner to
    -- resolve (see the finance exceptions report). Advance recovery below
    -- claims only the remaining room, exactly as before.

    v_advance_total := 0;
    v_advance_ids := '{}';
    v_advance_amounts := '{}';

    for v_adv in
      select a.*
        from hr.salary_advances a
       where a.staff_id = v_staff.staff_id
         and a.status = 'disbursed'
         and a.settled_amount < a.amount
         and not exists (
           select 1
             from hr.payroll_line_items li
             join hr.payroll_runs claimed_run on claimed_run.id = li.payroll_run_id
            where li.source_type = 'salary_advance'
              and li.source_id = a.id
              and claimed_run.status in ('calculated', 'approved')
              and (v_run.id is null or claimed_run.id <> v_run.id)
         )
       order by a.created_at, a.id
       for update of a
    loop
      v_planned := least(
        coalesce(v_adv.installment_amount, v_adv.amount - v_adv.settled_amount),
        v_adv.amount - v_adv.settled_amount
      );
      v_advance_amount := round(least(v_planned, v_remaining), 2);
      if v_advance_amount <= 0 then
        continue;
      end if;
      v_advance_ids := v_advance_ids || v_adv.id;
      v_advance_amounts := v_advance_amounts || v_advance_amount;
      v_advance_total := v_advance_total + v_advance_amount;
      v_remaining := round(v_remaining - v_advance_amount, 2);
    end loop;

    v_advance_total := round(v_advance_total, 2);

    insert into hr.payroll_statements (
      run_id, staff_id, basic_salary, allowances_total, additions_total,
      attendance_deduction, advance_deduction, other_deductions,
      deductions_total, absence_days, late_minutes, early_minutes,
      gross, net, currency_code, calculation_version
    ) values (
      v_run.id, v_staff.staff_id, round(v_comp.basic_salary, 2), v_allowances,
      round(v_additions, 2), v_attendance, v_advance_total,
      round(v_other_deductions, 2),
      round(v_attendance + v_advance_total + v_other_deductions, 2),
      v_metrics.absence_days, v_metrics.late_minutes, v_metrics.early_minutes,
      round(v_gross + v_additions, 2), round(v_remaining, 2),
      v_comp.currency_code,
      'hr-' || v_calc_seq
    )
    returning id into v_statement_id;

    insert into hr.payroll_line_items (
      statement_id, payroll_run_id, kind, category, source_type,
      source_id, label, amount
    ) values (
      v_statement_id, v_run.id, 'addition', 'basic', 'compensation',
      v_comp.id, '@basic', round(v_comp.basic_salary, 2)
    );

    if v_comp.housing_allowance > 0 then
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'addition', 'allowance', 'compensation',
        v_comp.id, '@housing_allowance', v_comp.housing_allowance
      );
    end if;

    if v_comp.transport_allowance > 0 then
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'addition', 'allowance', 'compensation',
        v_comp.id, '@transport_allowance', v_comp.transport_allowance
      );
    end if;

    if v_comp.other_allowance > 0 then
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'addition', 'allowance', 'compensation',
        v_comp.id, '@other_allowance', v_comp.other_allowance
      );
    end if;

    if v_unpaid > 0 then
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'deduction', 'attendance', 'attendance_policy',
        null, '@unpaid_leave', v_unpaid
      );
    end if;
    if round(v_attendance - v_unpaid, 2) > 0 then
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'deduction', 'attendance', 'attendance_policy',
        null, '@attendance', round(v_attendance - v_unpaid, 2)
      );
    end if;

    for i in 1 .. coalesce(array_length(v_claimed, 1), 0) loop
      select * into v_adj from hr.adjustments where id = v_claimed[i];
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id,
        case when v_adj.kind = 'deduction' then 'deduction' else 'addition' end,
        case
          when v_adj.kind <> 'deduction' then v_adj.kind
          when v_adj.source_type = 'cashier_discrepancy' then 'cashier_shortage'
          when v_adj.source_type = 'payroll_correction' then 'correction'
          else 'manual'
        end,
        'adjustment', v_adj.id,
        case when v_adj.effective_date < v_start then
          left(v_adj.reason, 100) || ' — ترحيل من '
            || to_char(v_adj.effective_date, 'YYYY-MM')
        else left(v_adj.reason, 120) end, v_adj.amount
      );
      update hr.adjustments
         set payroll_run_id = v_run.id
       where id = v_adj.id;
    end loop;

    for i in 1 .. coalesce(array_length(v_advance_ids, 1), 0) loop
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'deduction', 'advance', 'salary_advance',
        v_advance_ids[i], '@advance', v_advance_amounts[i]
      );
    end loop;

    v_count := v_count + 1;
    v_total_gross := v_total_gross + round(v_comp.basic_salary + v_allowances + v_additions, 2);
    v_total_deductions := v_total_deductions
      + round(v_attendance + v_advance_total + v_other_deductions, 2);
    v_total_net := v_total_net + round(v_remaining, 2);
  end loop;

  update hr.payroll_runs
     set status = 'calculated',
         calculated_by = v_me,
         calculated_at = now(),
         total_gross = v_total_gross,
         total_deductions = v_total_deductions,
         total_net = v_total_net,
         statement_count = v_count,
         note = case
                  when nullif(btrim(coalesce(p_note, '')), '') is null then note
                  else left(btrim(p_note), 500)
                end
   where id = v_run.id
   returning * into v_run;

  perform identity.audit(
    'hr.payroll.calculate',
    'payroll_run', v_run.id,
    jsonb_build_object('status', v_previous_status),
    jsonb_build_object(
      'period_year', p_period_year,
      'period_month', p_period_month,
      'status', 'calculated',
      'statement_count', v_count,
      'total_net', v_total_net
    ),
    null
  );

  return jsonb_build_object(
    'run_id', v_run.id,
    'period_year', p_period_year,
    'period_month', p_period_month,
    'status', 'calculated',
    'statement_count', v_count,
    'total_gross', v_total_gross,
    'total_deductions', v_total_deductions,
    'total_net', v_total_net
  );
end;
$fn$;

create or replace function public.admin_hr_preview_payroll(
  p_period_year  integer,
  p_period_month integer
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_settings      hr.settings%rowtype;
  v_start         date;
  v_period_end    date;
  v_run           hr.payroll_runs%rowtype;
  v_prev_run      hr.payroll_runs%rowtype;
  v_staff         record;
  v_comp          hr.compensations%rowtype;
  v_metrics       record;
  v_adj_row       hr.adjustments%rowtype;
  v_adv           hr.salary_advances%rowtype;
  v_allowances    numeric(12,2);
  v_gross         numeric(12,2);
  v_unpaid        numeric(12,2);
  v_att_base      numeric(12,2);
  v_attendance    numeric(12,2);
  v_additions     numeric(12,2);
  v_other_ded     numeric(12,2);
  v_cap           numeric(12,2);
  v_remaining     numeric(12,2);
  v_planned       numeric(12,2);
  v_advance_amt   numeric(12,2);
  v_advance_total numeric(12,2);
  v_lines         jsonb := '[]'::jsonb;
  v_prev_net      numeric(12,2);
  v_employees     jsonb := '[]'::jsonb;
  v_missing       jsonb := '[]'::jsonb;
  v_adj_due       jsonb;
begin
  perform hr.require_permission('hr.payroll.manage');
  if not identity.manages_all_branches() then
    raise exception 'the payroll preview needs all-branch scope'
      using errcode = '42501';
  end if;
  if p_period_year is null or p_period_year < 2000 or p_period_year > 2100 then
    raise exception 'invalid payroll year' using errcode = '22023';
  end if;
  if p_period_month is null or p_period_month not between 1 and 12 then
    raise exception 'invalid payroll month' using errcode = '22023';
  end if;
  v_start := make_date(p_period_year, p_period_month, 1);
  v_period_end := (v_start + interval '1 month')::date - 1;
  if v_start > current_date then
    raise exception 'this payroll period has not started yet' using errcode = '22023';
  end if;

  select * into v_settings from hr.settings where id = 1;
  select * into v_run from hr.payroll_runs r
   where r.period_year = p_period_year and r.period_month = p_period_month;
  select * into v_prev_run from hr.payroll_runs r
   where r.period_year = p_period_year - case when p_period_month = 1 then 1 else 0 end
     and r.period_month = case when p_period_month = 1 then 12 else p_period_month - 1 end;

  select coalesce(
           jsonb_agg(
             jsonb_build_object(
               'id', a.id,
               'staff_id', a.staff_id,
               'staff_name', sm.full_name,
               'kind', a.kind,
               'amount', a.amount,
               'due_date', a.effective_date,
               'reason', a.reason,
               'source_type', a.source_type,
               'deferred', a.effective_date < v_start
             ) order by a.effective_date, a.created_at, a.id
           ),
           '[]'::jsonb
         )
    into v_adj_due
    from hr.adjustments a
    join identity.staff_members sm on sm.id = a.staff_id
   where a.status = 'approved'
     and (a.payroll_run_id is null or a.payroll_run_id = v_run.id)
     and a.effective_date <= v_period_end;

  select coalesce(
           jsonb_agg(
             jsonb_build_object(
               'staff_id', sm.id,
               'staff_name', sm.full_name,
               'reason', 'no compensation covering the period'
             ) order by sm.full_name
           ),
           '[]'::jsonb
         )
    into v_missing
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

  for v_staff in
    select sm.id as staff_id, sm.full_name
      from identity.staff_members sm
      join hr.employment_records e on e.staff_id = sm.id
     where sm.status = 'active'
       and coalesce(e.employment_status, 'active') <> 'terminated'
       and exists (
         select 1 from hr.compensations c
          where c.staff_id = sm.id
            and c.effective_from <= v_period_end
            and (c.effective_to is null or c.effective_to >= v_start)
       )
     order by sm.full_name, sm.id
  loop
    select * into v_comp
      from hr.compensations c
     where c.staff_id = v_staff.staff_id
       and c.effective_from <= v_period_end
     order by c.effective_from desc
     limit 1;

    select * into v_metrics
      from hr.attendance_metrics_v2(v_staff.staff_id, v_start, v_period_end);

    v_lines := '[]'::jsonb;
    v_allowances := round(
      v_comp.housing_allowance + v_comp.transport_allowance
      + v_comp.other_allowance, 2);
    v_gross := round(v_comp.basic_salary + v_allowances, 2);
    v_unpaid := round(
      v_metrics.unpaid_leave_days * v_settings.unpaid_leave_day_rate, 2);
    if v_unpaid > v_gross then
      v_unpaid := v_gross;
    end if;
    v_att_base := least(
      round(
        v_metrics.absence_days * v_settings.absence_day_rate
        + v_metrics.late_minutes * v_settings.late_minute_rate
        + v_metrics.early_minutes * v_settings.early_minute_rate, 2
      ),
      v_gross - v_unpaid
    );
    v_attendance := round(v_att_base + v_unpaid, 2);
    v_additions := 0;
    v_other_ded := 0;
    v_cap := round(v_gross * v_settings.max_salary_deduction_percent / 100.0, 2);

    select round(coalesce(sum(a.amount), 0), 2)
      into v_additions
      from hr.adjustments a
     where a.staff_id = v_staff.staff_id
       and a.status = 'approved'
       and (a.payroll_run_id is null or a.payroll_run_id = v_run.id)
       and a.effective_date <= v_period_end
       and a.kind <> 'deduction';

    for v_adj_row in
      select a.*
        from hr.adjustments a
       where a.staff_id = v_staff.staff_id
         and a.status = 'approved'
         and (a.payroll_run_id is null or a.payroll_run_id = v_run.id)
         and a.effective_date <= v_period_end
       order by a.effective_date, a.created_at, a.id
    loop
      if v_adj_row.kind = 'deduction' then
        if v_adj_row.source_type = 'cashier_discrepancy' then
          if not v_settings.cashier_deduction_allowed
             or v_adj_row.amount > v_cap then
            v_lines := v_lines || jsonb_build_object(
              'kind', 'deduction', 'state', 'cap_blocked',
              'label', left(v_adj_row.reason, 120), 'amount', v_adj_row.amount);
            continue;
          end if;
        end if;
        if round(v_other_ded + v_adj_row.amount, 2)
           > round(v_gross + v_additions - v_attendance, 2) then
          v_lines := v_lines || jsonb_build_object(
            'kind', 'deduction', 'state', 'suspended',
            'label', left(v_adj_row.reason, 120), 'amount', v_adj_row.amount);
          continue;
        end if;
        v_other_ded := v_other_ded + v_adj_row.amount;
        if v_adj_row.source_type = 'cashier_discrepancy' then
          v_cap := round(v_cap - v_adj_row.amount, 2);
        end if;
      else
        -- Already included above; this pass contributes the due line only.
        null;
      end if;
      v_lines := v_lines || jsonb_build_object(
        'kind', case when v_adj_row.kind = 'deduction' then 'deduction' else 'addition' end,
        'state', case when v_adj_row.effective_date < v_start then 'deferred' else 'due' end,
        'label', left(v_adj_row.reason, 120),
        'amount', v_adj_row.amount);
    end loop;

    v_remaining := round(v_gross + v_additions - v_attendance - v_other_ded, 2);
    v_advance_total := 0;
    for v_adv in
      select a.*
        from hr.salary_advances a
       where a.staff_id = v_staff.staff_id
         and a.status = 'disbursed'
         and a.settled_amount < a.amount
         and not exists (
           select 1
             from hr.payroll_line_items li
             join hr.payroll_runs claimed_run on claimed_run.id = li.payroll_run_id
            where li.source_type = 'salary_advance'
              and li.source_id = a.id
              and claimed_run.status in ('calculated', 'approved')
              and (v_run.id is null or claimed_run.id <> v_run.id)
         )
       order by a.created_at, a.id
    loop
      v_planned := least(
        coalesce(v_adv.installment_amount, v_adv.amount - v_adv.settled_amount),
        v_adv.amount - v_adv.settled_amount);
      v_advance_amt := round(least(v_planned, v_remaining), 2);
      if v_advance_amt <= 0 then
        continue;
      end if;
      v_lines := v_lines || jsonb_build_object(
        'kind', 'deduction', 'state', 'advance',
        'label', '@advance', 'amount', v_advance_amt);
      v_advance_total := v_advance_total + v_advance_amt;
      v_remaining := round(v_remaining - v_advance_amt, 2);
    end loop;

    v_prev_net := null;
    if v_prev_run.id is not null and v_prev_run.status in ('approved', 'paid') then
      select st.net into v_prev_net
        from hr.payroll_statements st
       where st.run_id = v_prev_run.id
         and st.staff_id = v_staff.staff_id;
    end if;

    v_employees := v_employees || jsonb_build_object(
      'staff_id', v_staff.staff_id,
      'staff_name', v_staff.full_name,
      'compensation_id', v_comp.id,
      'compensation_from', v_comp.effective_from,
      'basic_salary', round(v_comp.basic_salary, 2),
      'allowances_total', v_allowances,
      'gross', v_gross,
      'absence_days', v_metrics.absence_days,
      'late_minutes', v_metrics.late_minutes,
      'early_minutes', v_metrics.early_minutes,
      'paid_leave_days', v_metrics.paid_leave_days,
      'unpaid_leave_days', v_metrics.unpaid_leave_days,
      'attendance_deduction', v_attendance,
      'attendance_deduction_base', v_att_base,
      'unpaid_leave_deduction', v_unpaid,
      'additions_total', round(v_additions, 2),
      'other_deductions', round(v_other_ded, 2),
      'advance_planned', v_advance_total,
      'net_preview', v_remaining,
      'previous_net', v_prev_net,
      'lines', v_lines);
  end loop;

  return jsonb_build_object(
    'period_year', p_period_year,
    'period_month', p_period_month,
    'run', case
      when v_run.id is null then null
      else jsonb_build_object(
        'run_id', v_run.id,
        'status', v_run.status,
        'calc_seq', v_run.calc_seq,
        'statement_count', v_run.statement_count,
        'total_gross', v_run.total_gross,
        'total_deductions', v_run.total_deductions,
        'total_net', v_run.total_net,
        'closed_at', v_run.closed_at)
    end,
    'policy', jsonb_build_object(
      'absence_day_rate', v_settings.absence_day_rate,
      'late_minute_rate', v_settings.late_minute_rate,
      'early_minute_rate', v_settings.early_minute_rate,
      'unpaid_leave_day_rate', v_settings.unpaid_leave_day_rate,
      'max_salary_deduction_percent', v_settings.max_salary_deduction_percent,
      'cashier_deduction_allowed', v_settings.cashier_deduction_allowed),
    'previous_month', case
      when v_prev_run.id is null
        or v_prev_run.status not in ('approved', 'paid') then null
      else jsonb_build_object(
        'period_year', v_prev_run.period_year,
        'period_month', v_prev_run.period_month,
        'status', v_prev_run.status,
        'statement_count', v_prev_run.statement_count,
        'total_gross', v_prev_run.total_gross,
        'total_deductions', v_prev_run.total_deductions,
        'total_net', v_prev_run.total_net)
    end,
    'employees', v_employees,
    'adjustments_due', v_adj_due,
    'missing_data', v_missing
  );
end;
$fn$;
revoke all on function public.admin_hr_generate_payroll(integer, integer, text)
  from public, anon;
grant execute on function public.admin_hr_generate_payroll(integer, integer, text)
  to authenticated;
revoke all on function public.admin_hr_preview_payroll(integer, integer)
  from public, anon;
grant execute on function public.admin_hr_preview_payroll(integer, integer)
  to authenticated;

notify pgrst, 'reload schema';
