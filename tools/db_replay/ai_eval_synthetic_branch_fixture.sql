-- Replay-only dependency fixture for the isolated AI evaluation migration.
-- Production branch records are never copied into the disposable database.
insert into core.branches (
  id, brand_id, code, name_ar, name_en, address, is_active
) values
  ('d3900000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', '1',
   'فرع اختبار اصطناعي 1', 'TEST ONLY Branch 1', 'isolated replay', true),
  ('d3900000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', '2',
   'فرع اختبار اصطناعي 2', 'TEST ONLY Branch 2', 'isolated replay', true)
on conflict (code) do nothing;

do $fixture$
begin
  if (select count(*) from core.branches where code in ('1','2') and is_active) <> 2 then
    raise exception 'isolated AI evaluation branch fixture did not produce both active scope branches';
  end if;
end;
$fixture$;
