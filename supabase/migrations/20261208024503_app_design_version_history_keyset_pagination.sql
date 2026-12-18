-- Bounded, keyset-paginated metadata reads for Theme Studio history.
-- The existing one-shot RPC stays available for older clients; current Admin
-- clients use this endpoint so opening history never materializes the full log.
create or replace function public.admin_list_app_design_versions_page(
  p_before_version integer default null,
  p_limit integer default 30
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_limit integer := least(greatest(coalesce(p_limit, 30), 1), 100);
  v_items jsonb;
  v_has_more boolean;
  v_next_before_version integer;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('design.edit') then
    raise exception 'missing permission: design.edit' using errcode = '42501';
  end if;
  if p_before_version is not null and p_before_version < 1 then
    raise exception 'version cursor out of range' using errcode = '22023';
  end if;

  with candidates as materialized (
    select v.id, v.version_number, v.published_at, v.schema_version,
           v.name, v.note
      from core.app_design_versions as v
     where p_before_version is null
        or v.version_number < p_before_version
     order by v.version_number desc
     limit v_limit + 1
  ),
  page as materialized (
    select *
      from candidates
     order by version_number desc
     limit v_limit
  )
  select
    coalesce(
      jsonb_agg(
        jsonb_build_object(
          'id', page.id,
          'version_number', page.version_number,
          'published_at', page.published_at,
          'schema_version', page.schema_version,
          'name', page.name,
          'note', page.note
        ) order by page.version_number desc
      ),
      '[]'::jsonb
    ),
    (select count(*) > v_limit from candidates),
    case
      when (select count(*) > v_limit from candidates)
      then (select min(version_number) from page)
      else null
    end
    into v_items, v_has_more, v_next_before_version
    from page;

  return jsonb_build_object(
    'items', v_items,
    'has_more', v_has_more,
    'next_before_version', v_next_before_version
  );
end;
$fn$;

revoke all on function public.admin_list_app_design_versions_page(integer, integer)
  from public, anon;
grant execute on function public.admin_list_app_design_versions_page(integer, integer)
  to authenticated;

comment on function public.admin_list_app_design_versions_page(integer, integer) is
  'Returns up to 100 app design version metadata rows using the unique version_number keyset; requires active staff with design.edit.';
