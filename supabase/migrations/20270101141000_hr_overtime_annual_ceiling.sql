-- Keep annual overtime hours within the default 720-hour limit in Article 22
-- of the Implementing Regulations. Exceeding hours by worker consent is not
-- enabled until the application can retain verifiable worker consent.
create or replace function hr.guard_annual_overtime_hours()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_year_start date;
  v_year_end date;
  v_reserved numeric(12,2);
begin
  if new.kind <> 'overtime' or new.status not in ('pending','approved') then
    return new;
  end if;
  if new.quantity is null or new.quantity <= 0 then
    raise exception 'overtime adjustment must include positive hours'
      using errcode = '23514';
  end if;

  -- Serialize reservations for a worker so concurrent requests cannot pass
  -- the annual ceiling against the same pre-insert total.
  perform 1 from identity.staff_members s
   where s.id = new.staff_id
   for update;
  if not found then
    raise exception 'overtime worker was not found' using errcode = '23503';
  end if;

  v_year_start := make_date(extract(year from new.effective_date)::integer, 1, 1);
  v_year_end := (v_year_start + interval '1 year')::date;
  select coalesce(sum(a.quantity), 0)
    into v_reserved
    from hr.adjustments a
   where a.staff_id = new.staff_id
     and a.kind = 'overtime'
     and a.status in ('pending','approved')
     and a.effective_date >= v_year_start
     and a.effective_date < v_year_end
     and a.id is distinct from new.id;

  if v_reserved + new.quantity > 720 then
    raise exception 'annual overtime limit of 720 hours would be exceeded; worker consent workflow is unavailable'
      using errcode = '23514';
  end if;
  return new;
end;
$fn$;

drop trigger if exists tr_hr_annual_overtime_hours on hr.adjustments;
create trigger tr_hr_annual_overtime_hours
before insert or update of staff_id, kind, quantity, effective_date, status
on hr.adjustments
for each row execute function hr.guard_annual_overtime_hours();

revoke all on function hr.guard_annual_overtime_hours()
  from public, anon, authenticated;
