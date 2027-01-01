\set ON_ERROR_STOP on
-- Run with the seeded customer catalog. Skip examples absent from a local seed.
do $test$
declare
  example record;
  first_name text;
  checked integer := 0;
begin
  for example in select * from (values
    ('لاتيه','لاتيه'), ('لاتية','لاتيه'), ('لتيه','لاتيه'), ('لاته','لاتيه'),
    ('latet','لاتيه'), ('LATTTE','لاتيه'), ('capuccino','كابتشينو'),
    ('كويكز','%كوكيز%'), ('كروسان','كرواسون%'), ('croisant','كرواسون%'),
    ('ايس سبنش لاتيه','آيس سبانش لاتية')
  ) as examples(term,expected)
  loop
    if exists (select from catalog.products p where p.is_active and p.archived_at is null
               and p.name_ar like example.expected) then
      select s.name_ar into first_name from catalog.search_products(example.term) s limit 1;
      if first_name is null or first_name not like example.expected then
        raise exception 'Unexpected first result for %: %', example.term, first_name;
      end if;
      checked := checked + 1;
    end if;
  end loop;
  if checked = 0 then raise warning 'No matching search fixtures'; end if;
  if exists(select from catalog.search_products('ايس عبثعبث')) then
    raise exception 'Unrelated second word was ignored';
  end if;
  if exists(select from catalog.search_products('لاته',p_max_price=>0) s
            where s.effective_price > 0) then
    raise exception 'Price filter failed';
  end if;
  if exists(select from catalog.search_products('لاته',p_sort=>'priceLowHigh') with ordinality a
            join catalog.search_products('لاته',p_sort=>'priceLowHigh') with ordinality b
              on b.ordinality=a.ordinality+1 where b.effective_price<a.effective_price) then
    raise exception 'Price sorting failed';
  end if;
  if exists(select from catalog.search_products('لاته',p_page_size=>1,p_page=>1) a
            join catalog.search_products('لاته',p_page_size=>1,p_page=>2) b using(id)) then
    raise exception 'Duplicate page result';
  end if;
end
$test$;

select case
  when p.prosecdef
   and has_function_privilege(
         'service_role',
         'catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'authenticated',
         'catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)',
         'EXECUTE'
       )
  then 'PASS'
  else 'FAIL: typo search changed the existing service-only RPC boundary'
end as search_permissions
from pg_proc p
where p.oid = 'catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)'::regprocedure;
