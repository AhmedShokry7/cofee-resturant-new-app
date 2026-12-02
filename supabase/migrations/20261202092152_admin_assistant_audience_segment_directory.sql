-- Forward-only release for the owner-authorized AI assistant implementation.

begin;

create or replace function public.admin_assistant_audience_segment_directory(
  p_search text default null,
  p_limit integer default 30
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_search text := nullif(btrim(p_search), '');
  v_limit integer := greatest(1, least(coalesce(p_limit, 30), 50));
  v_segments jsonb;
  v_total integer;
begin
  if not identity.is_staff() or not identity.has_permission('marketing.audience.read') then
    raise exception 'missing permission: marketing.audience.read' using errcode = '42501';
  end if;
  if p_search is not null and length(p_search) > 100 then
    raise exception 'search text is too long' using errcode = '22023';
  end if;

  select count(*)::integer into v_total
  from marketing.campaign_segments s
  where s.archived_at is null
    and (v_search is null or s.name ilike '%' || v_search || '%'
      or coalesce(s.description, '') ilike '%' || v_search || '%');

  select coalesce(jsonb_agg(to_jsonb(page) order by page.name), '[]'::jsonb)
  into v_segments
  from (
    select s.id, s.name, s.description, s.segment_type, s.updated_at,
      case when jsonb_typeof(s.definition->'conditions') = 'array'
        then jsonb_array_length(s.definition->'conditions') else 0 end as condition_count
    from marketing.campaign_segments s
    where s.archived_at is null
      and (v_search is null or s.name ilike '%' || v_search || '%'
        or coalesce(s.description, '') ilike '%' || v_search || '%')
    order by s.updated_at desc, s.name
    limit v_limit + 1
  ) page;

  return jsonb_build_object(
    'total', v_total,
    'truncated', v_total > v_limit,
    'complete', v_total <= v_limit,
    'segments', case
      when jsonb_array_length(v_segments) > v_limit then (
        select coalesce(jsonb_agg(item order by ordinal), '[]'::jsonb)
        from jsonb_array_elements(v_segments) with ordinality as expanded(item, ordinal)
        where expanded.ordinal <= v_limit
      )
      else v_segments
    end
  );
end;
$fn$;

revoke all on function public.admin_assistant_audience_segment_directory(text, integer) from public, anon;
grant execute on function public.admin_assistant_audience_segment_directory(text, integer) to authenticated;

notify pgrst, 'reload schema';
commit;
