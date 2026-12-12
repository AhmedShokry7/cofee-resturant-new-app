-- Archived products are hidden from the catalogue and can no longer be sold.
-- Let their SKU and slug be reused while keeping active catalogue identifiers
-- unique. Product rows remain archived for historical order references.
do $migration$
declare
  constraint_name text;
begin
  for constraint_name in
    select conname
      from pg_constraint
     where conrelid = 'catalog.products'::regclass
       and contype = 'u'
       and (
         select array_agg(a.attname order by key_column.ordinality)
           from unnest(conkey) with ordinality as key_column(attnum, ordinality)
           join pg_attribute a
             on a.attrelid = conrelid and a.attnum = key_column.attnum
       ) in (array['sku']::name[], array['slug']::name[])
  loop
    execute format('alter table catalog.products drop constraint %I', constraint_name);
  end loop;
end
$migration$;

create unique index if not exists products_active_sku_unique
  on catalog.products (sku)
  where archived_at is null;

create unique index if not exists products_active_slug_unique
  on catalog.products (slug)
  where archived_at is null;
