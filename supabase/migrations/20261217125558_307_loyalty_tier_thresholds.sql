-- Configure customer membership tiers from the loyalty admin page.
-- Thresholds measure lifetime points. Only Bronze is seeded; administrators
-- choose the remaining thresholds so no sample business values are imposed.

create table if not exists loyalty.loyalty_tier_thresholds (
  tier text primary key
    check (tier in ('bronze', 'silver', 'gold', 'platinum')),
  sort_order smallint not null unique
    check (sort_order between 0 and 3),
  minimum_lifetime_points integer,
  updated_at timestamptz not null default now(),
  constraint ck_loyalty_tier_minimum check (
    (tier = 'bronze' and minimum_lifetime_points = 0)
    or
    (tier <> 'bronze' and (minimum_lifetime_points is null or minimum_lifetime_points > 0))
  ),
  constraint ck_loyalty_tier_order check (
    (tier = 'bronze' and sort_order = 0)
    or (tier = 'silver' and sort_order = 1)
    or (tier = 'gold' and sort_order = 2)
    or (tier = 'platinum' and sort_order = 3)
  )
);

comment on table loyalty.loyalty_tier_thresholds is
  'Admin-configured lifetime point thresholds for customer membership tiers.';

create unique index if not exists uq_loyalty_tier_minimum
  on loyalty.loyalty_tier_thresholds (minimum_lifetime_points)
  where minimum_lifetime_points is not null;

insert into loyalty.loyalty_tier_thresholds
  (tier, sort_order, minimum_lifetime_points)
values
  ('bronze', 0, 0),
  ('silver', 1, null),
  ('gold', 2, null),
  ('platinum', 3, null)
on conflict (tier) do nothing;

alter table loyalty.loyalty_tier_thresholds enable row level security;
drop policy if exists loyalty_tier_thresholds_public_read
  on loyalty.loyalty_tier_thresholds;
create policy loyalty_tier_thresholds_public_read
  on loyalty.loyalty_tier_thresholds
  for select to anon, authenticated
  using (true);

grant usage on schema loyalty to anon, authenticated;
grant select on loyalty.loyalty_tier_thresholds to anon, authenticated;

create or replace view public.loyalty_tier_thresholds
with (security_invoker = true) as
  select tier, sort_order, minimum_lifetime_points
    from loyalty.loyalty_tier_thresholds;

grant select on public.loyalty_tier_thresholds to anon, authenticated;

create or replace function loyalty.set_account_tier_from_lifetime_points()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  new.tier := coalesce(
    (
      select t.tier
        from loyalty.loyalty_tier_thresholds t
       where t.minimum_lifetime_points is not null
         and t.minimum_lifetime_points <= new.lifetime_points
       order by t.minimum_lifetime_points desc, t.sort_order desc
       limit 1
    ),
    'bronze'
  );
  return new;
end;
$fn$;

drop trigger if exists tr_loyalty_account_tier_from_lifetime_points
  on loyalty.loyalty_accounts;
create trigger tr_loyalty_account_tier_from_lifetime_points
  before insert or update of lifetime_points on loyalty.loyalty_accounts
  for each row execute function loyalty.set_account_tier_from_lifetime_points();

create or replace function public.admin_loyalty_tier_thresholds()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('loyalty.read') then
    raise exception 'missing permission: loyalty.read' using errcode = '42501';
  end if;

  return coalesce(
    (
      select jsonb_agg(
        jsonb_build_object(
          'tier', tier,
          'sort_order', sort_order,
          'minimum_lifetime_points', minimum_lifetime_points
        ) order by sort_order
      )
        from loyalty.loyalty_tier_thresholds
    ),
    '[]'::jsonb
  );
end;
$fn$;

revoke all on function public.admin_loyalty_tier_thresholds() from public, anon;
grant execute on function public.admin_loyalty_tier_thresholds() to authenticated;

create or replace function public.admin_save_loyalty_tier_thresholds(
  p_thresholds jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_count integer;
  v_distinct_count integer;
  v_bronze integer;
  v_silver integer;
  v_gold integer;
  v_platinum integer;
  v_old jsonb;
  v_new jsonb;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('loyalty.write') then
    raise exception 'missing permission: loyalty.write' using errcode = '42501';
  end if;
  if p_thresholds is null or jsonb_typeof(p_thresholds) <> 'array'
     or jsonb_array_length(p_thresholds) <> 4 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_thresholds');
  end if;

  begin
    select count(*), count(distinct tier)
      into v_count, v_distinct_count
      from jsonb_to_recordset(p_thresholds) as x(
        tier text,
        minimum_lifetime_points integer
      );

    select minimum_lifetime_points into v_bronze
      from jsonb_to_recordset(p_thresholds) as x(tier text, minimum_lifetime_points integer)
     where tier = 'bronze';
    select minimum_lifetime_points into v_silver
      from jsonb_to_recordset(p_thresholds) as x(tier text, minimum_lifetime_points integer)
     where tier = 'silver';
    select minimum_lifetime_points into v_gold
      from jsonb_to_recordset(p_thresholds) as x(tier text, minimum_lifetime_points integer)
     where tier = 'gold';
    select minimum_lifetime_points into v_platinum
      from jsonb_to_recordset(p_thresholds) as x(tier text, minimum_lifetime_points integer)
     where tier = 'platinum';
  exception
    when others then
      return jsonb_build_object('ok', false, 'reason', 'invalid_thresholds');
  end;

  if v_count <> 4 or v_distinct_count <> 4
     or v_bronze is distinct from 0
     or v_silver is null or v_silver <= 0
     or v_gold is null or v_gold <= v_silver
     or v_platinum is null or v_platinum <= v_gold then
    return jsonb_build_object('ok', false, 'reason', 'invalid_thresholds');
  end if;

  select coalesce(jsonb_agg(to_jsonb(t) order by sort_order), '[]'::jsonb)
    into v_old
    from loyalty.loyalty_tier_thresholds t;

  update loyalty.loyalty_tier_thresholds t
     set minimum_lifetime_points = x.minimum_lifetime_points,
         updated_at = now()
    from jsonb_to_recordset(p_thresholds) as x(
      tier text,
      minimum_lifetime_points integer
    )
   where t.tier = x.tier;

  update loyalty.loyalty_accounts a
     set tier = coalesce(
       (
         select t.tier
           from loyalty.loyalty_tier_thresholds t
          where t.minimum_lifetime_points <= a.lifetime_points
          order by t.minimum_lifetime_points desc
          limit 1
       ),
       'bronze'
     )
   where a.tier is distinct from coalesce(
     (
       select t.tier
         from loyalty.loyalty_tier_thresholds t
        where t.minimum_lifetime_points <= a.lifetime_points
        order by t.minimum_lifetime_points desc
        limit 1
     ),
     'bronze'
   );

  select coalesce(jsonb_agg(to_jsonb(t) order by sort_order), '[]'::jsonb)
    into v_new
    from loyalty.loyalty_tier_thresholds t;

  perform identity.audit(
    'loyalty.tiers.update',
    'loyalty_tier_thresholds',
    null,
    v_old,
    v_new
  );

  return jsonb_build_object('ok', true);
end;
$fn$;

revoke all on function public.admin_save_loyalty_tier_thresholds(jsonb)
  from public, anon;
grant execute on function public.admin_save_loyalty_tier_thresholds(jsonb)
  to authenticated;
