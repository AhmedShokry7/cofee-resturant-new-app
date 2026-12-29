-- Bound the lifetime of personal memories. Consent and explicit deletion remain
-- authoritative; expiry is an additional retention limit.

alter table ai.customer_memory
  add column if not exists expires_at timestamptz;

update ai.customer_memory m
set expires_at = m.last_seen + case m.kind
  when 'fact' then interval '365 days'
  when 'preference' then interval '180 days'
  when 'opinion' then interval '180 days'
  else interval '60 days'
end
where m.expires_at is null;

alter table ai.customer_memory
  alter column expires_at set not null;

create or replace function ai.set_customer_memory_expiry()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if new.status = 'active' then
    new.expires_at := new.last_seen + case new.kind
      when 'fact' then interval '365 days'
      when 'preference' then interval '180 days'
      when 'opinion' then interval '180 days'
      else interval '60 days'
    end;
  end if;
  return new;
end;
$fn$;

drop trigger if exists tr_customer_memory_expiry on ai.customer_memory;
create trigger tr_customer_memory_expiry
  before insert or update of kind, last_seen, status on ai.customer_memory
  for each row execute function ai.set_customer_memory_expiry();

create index if not exists ix_customer_memory_expiry
  on ai.customer_memory (expires_at)
  where status = 'active';

create or replace function public.assistant_recall_memory(
  p_query text default '',
  p_limit integer default 12,
  p_customer uuid default null
)
returns table (
  id uuid,
  kind text,
  memory_key text,
  value text,
  confidence real,
  source text,
  last_seen timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  p_customer := coalesce(p_customer, auth.uid());
  if not public.assistant_may_touch(p_customer) then
    return;
  end if;

  if not coalesce(
    (select c.memory_enabled from ai.assistant_memory_consent c
      where c.customer_id = p_customer), false) then
    return;
  end if;

  return query
    select m.id, m.kind, m.memory_key,
           case when m.is_secret then null else m.value end as value,
           m.confidence, m.source, m.last_seen
    from ai.customer_memory m
    where m.customer_id = p_customer
      and m.status = 'active'
      and m.expires_at > now()
      and (
        btrim(coalesce(p_query, '')) = ''
        or extensions.similarity(m.memory_key, p_query) > 0.15
        or extensions.similarity(coalesce(m.value, ''), p_query) > 0.15
        or coalesce(m.value, '') ilike '%' || btrim(p_query) || '%'
      )
    order by
      case when btrim(coalesce(p_query, '')) = '' then 1
           else greatest(
             extensions.similarity(m.memory_key, p_query),
             extensions.similarity(coalesce(m.value, ''), p_query)
           ) end desc,
      case m.kind when 'fact' then 4 when 'preference' then 3
                  when 'opinion' then 2 else 1 end desc,
      m.last_seen desc
    limit greatest(1, least(coalesce(p_limit, 12), 40));
end;
$fn$;

comment on function public.assistant_recall_memory(text, integer, uuid) is
  'Returns only consented, owner-scoped active memories that have not expired; secret values stay redacted.';

create or replace function public.prune_expired_customer_memory()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_count integer;
begin
  delete from ai.customer_memory m where m.expires_at <= now();
  get diagnostics v_count = row_count;
  return v_count;
end;
$fn$;

revoke all on function public.prune_expired_customer_memory()
  from public, anon, authenticated;
grant execute on function public.prune_expired_customer_memory()
  to service_role;

do $do$
declare
  v_job_exists boolean;
begin
  if to_regclass('cron.job') is not null then
    execute 'select exists (select 1 from cron.job where jobname = $1)'
      into v_job_exists using 'prune-expired-customer-memory';
    if not v_job_exists then
      execute 'select cron.schedule($1, $2, $3)'
        using 'prune-expired-customer-memory', '30 3 * * *',
          'select public.prune_expired_customer_memory();';
    end if;
  end if;
end
$do$;

notify pgrst, 'reload schema';
