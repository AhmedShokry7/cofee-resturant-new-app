begin;

-- Annual leave is a statutory entitlement. Future leave type or policy edits
-- cannot configure the annual leave floor below 21 calendar days per service
-- year. The tenure-based 30-day entitlement is handled separately below.
update hr.leave_types
   set default_annual_days = greatest(coalesce(default_annual_days, 0), 21)
 where code = 'annual';

create or replace function hr.enforce_annual_leave_floor()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_code text;
begin
 if tg_table_name = 'leave_types' then
   if new.code='annual' and coalesce(new.default_annual_days,0)<21 then
     raise exception 'annual leave default cannot be below 21 days'
       using errcode='23514';
   end if;
   return new;
 end if;
 select code into v_code from hr.leave_types where id=new.leave_type_id;
 if v_code='annual' and new.annual_entitlement_days<21 then
   raise exception 'annual leave policy cannot be below 21 days'
     using errcode='23514';
 end if;
 return new;
end;
$fn$;
revoke all on function hr.enforce_annual_leave_floor() from public,anon,authenticated;

drop trigger if exists tr_hr_annual_leave_type_floor on hr.leave_types;
create trigger tr_hr_annual_leave_type_floor
before insert or update of code,default_annual_days on hr.leave_types
for each row execute function hr.enforce_annual_leave_floor();

drop trigger if exists tr_hr_annual_leave_policy_floor on hr.leave_policy_versions;
create trigger tr_hr_annual_leave_policy_floor
before insert or update of leave_type_id,annual_entitlement_days on hr.leave_policy_versions
for each row execute function hr.enforce_annual_leave_floor();

notify pgrst,'reload schema';
commit;
