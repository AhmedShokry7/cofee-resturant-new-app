-- Forward-only release for the owner-authorized AI assistant implementation.

-- Agent branch directory: scoped before data leaves the database.
-- The admin UI's broad admin_branches RPC is unsuitable for the agent because
-- settings.write alone does not imply access to every branch.
create or replace function public.admin_assistant_managed_branches()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not identity.is_staff()
     or not identity.has_permission('settings.write') then
    raise exception 'missing settings permission' using errcode = '42501';
  end if;
  return (
    with managed as materialized (
      select b.id, b.code, b.name_ar, b.name_en, b.is_active,
        b.opens_at, b.closes_at, b.latitude, b.longitude
      from core.branches b
      where identity.can_manage_branch(b.id)
    ), scoped as (
      select id, code, name_ar, name_en, is_active, opens_at, closes_at
      from managed
      order by is_active desc, name_ar, id
      limit 101
    )
    select jsonb_build_object(
      'metrics', (
        select jsonb_build_object(
          'total', count(*)::integer,
          'active', count(*) filter (where m.is_active)::integer,
          'inactive', count(*) filter (where not m.is_active)::integer,
          'without_location', count(*) filter (
            where m.latitude is null or m.longitude is null
          )::integer,
          'active_zones_covered', (
            select count(distinct dzb.zone_id)::integer
            from core.delivery_zone_branches dzb
            join core.delivery_zones dz on dz.id = dzb.zone_id
            join managed covered on covered.id = dzb.branch_id
            where dz.is_active and covered.is_active
          )
        ) from managed m
      ),
      'branches', coalesce((
        select jsonb_agg(to_jsonb(row) order by row.is_active desc,
          row.name_ar, row.id)
        from (
          select * from scoped
          order by is_active desc, name_ar, id
          limit 100
        ) row
      ), '[]'::jsonb),
      'truncated', (select count(*) > 100 from scoped)
    )
  );
end;
$$;

revoke all on function public.admin_assistant_managed_branches()
  from public, anon;
grant execute on function public.admin_assistant_managed_branches()
  to authenticated;
