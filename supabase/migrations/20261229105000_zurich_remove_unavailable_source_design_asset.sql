begin;
set local lock_timeout = '3s';
set local statement_timeout = '30s';

do $migration$
declare
  v_source_url constant text := 'https://webzzasosevzymftgszn.supabase.co/storage/v1/object/public/product-images/design/1796903243970155.png';
begin
  if (select count(*) from core.app_settings
       where key in ('app_design_draft', 'app_design_published')) <> 2
     or exists (
       select 1 from core.app_settings
        where key in ('app_design_draft', 'app_design_published')
          and (length(value::text) - length(replace(value::text, v_source_url, '')))
              / length(v_source_url) <> 1
     ) then
    raise exception 'Zurich design settings no longer match the captured missing asset reference';
  end if;

  update core.app_settings
     set value = replace(value::text, v_source_url, '')::jsonb
   where key in ('app_design_draft', 'app_design_published');

  if exists (
    select 1 from core.app_settings
     where key in ('app_design_draft', 'app_design_published')
       and value::text like '%' || v_source_url || '%'
  ) then
    raise exception 'Unavailable Seoul design asset reference remains active';
  end if;
end;
$migration$;

commit;
