-- Disposable PostgreSQL replay fixture only. Never execute against Supabase.
insert into core.branches
  (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('10dbfb03-ed35-4a79-9116-c44c7bb0ec66',
   '00000000-0000-4000-8000-000000000001',
   'TEST_PHASE13', 'TEST ONLY — NOT A CUSTOMER BRANCH',
   'TEST ONLY — NOT A CUSTOMER BRANCH', 'TEST ONLY', false,
   '{"phase13_test_run_id":"b105bd82-18df-4e6a-9b10-306d5ed5e1bc"}'::jsonb)
on conflict (id) do nothing;
