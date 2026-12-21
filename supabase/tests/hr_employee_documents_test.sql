-- Isolated contract for private employee document lifecycle and scope.
-- Every identity, object, document, and audit event rolls back with this test.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('4d500000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'DOC-A', 'فرع مستندات', 'Document Branch A', 'addr', true, '{}'::jsonb),
  ('4d500000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'DOC-B', 'فرع آخر', 'Document Branch B', 'addr', true, '{}'::jsonb);

insert into auth.users (id, email) values
  ('5d500000-0000-4000-8000-000000000001', 'doc-owner@test.local'),
  ('5d500000-0000-4000-8000-000000000002', 'doc-manager@test.local'),
  ('5d500000-0000-4000-8000-000000000003', 'doc-target-a@test.local'),
  ('5d500000-0000-4000-8000-000000000004', 'doc-target-b@test.local'),
  ('5d500000-0000-4000-8000-000000000005', 'doc-cashier@test.local'),
  ('5d500000-0000-4000-8000-000000000006', 'doc-manager-b@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('6d500000-0000-4000-8000-000000000001', '5d500000-0000-4000-8000-000000000001', 'active', 'Document Owner', 'doc-owner@test.local'),
  ('6d500000-0000-4000-8000-000000000002', '5d500000-0000-4000-8000-000000000002', 'active', 'Document Manager', 'doc-manager@test.local'),
  ('6d500000-0000-4000-8000-000000000003', '5d500000-0000-4000-8000-000000000003', 'active', 'Employee A', 'doc-target-a@test.local'),
  ('6d500000-0000-4000-8000-000000000004', '5d500000-0000-4000-8000-000000000004', 'active', 'Employee B', 'doc-target-b@test.local'),
  ('6d500000-0000-4000-8000-000000000005', '5d500000-0000-4000-8000-000000000005', 'active', 'Document Cashier', 'doc-cashier@test.local'),
  ('6d500000-0000-4000-8000-000000000006', '5d500000-0000-4000-8000-000000000006', 'active', 'Document Manager B', 'doc-manager-b@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d500000-0000-4000-8000-000000000001', r.id, null from identity.roles r where r.code = 'owner';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d500000-0000-4000-8000-000000000002', r.id, '4d500000-0000-4000-8000-000000000001' from identity.roles r where r.code = 'branch_manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d500000-0000-4000-8000-000000000003', r.id, '4d500000-0000-4000-8000-000000000001' from identity.roles r where r.code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d500000-0000-4000-8000-000000000004', r.id, '4d500000-0000-4000-8000-000000000002' from identity.roles r where r.code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d500000-0000-4000-8000-000000000005', r.id, '4d500000-0000-4000-8000-000000000001' from identity.roles r where r.code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d500000-0000-4000-8000-000000000006', r.id, '4d500000-0000-4000-8000-000000000002' from identity.roles r where r.code = 'branch_manager';

-- Seed a second-branch object as the database owner so the test proves SELECT
-- isolation against an existing row, not merely an empty result set.
insert into storage.objects(bucket_id, name, owner, metadata)
values ('hr-employee-documents', '6d500000-0000-4000-8000-000000000004/44444444-4444-4444-8444-444444444444.pdf', '5d500000-0000-4000-8000-000000000006', '{"mimetype":"application/pdf","size":128}'::jsonb);

do $$
begin
  if (select public from storage.buckets where id = 'hr-employee-documents') is distinct from false then
    raise exception 'FAIL documents: HR bucket must be private';
  end if;
  if has_table_privilege('authenticated', 'hr.employee_documents', 'select')
     or has_table_privilege('authenticated', 'hr.employee_document_events', 'select') then
    raise exception 'FAIL documents: authenticated has direct metadata or audit access';
  end if;
  if (select relrowsecurity from pg_class where oid = 'hr.employee_documents'::regclass) is distinct from true
     or (select relrowsecurity from pg_class where oid = 'hr.employee_document_events'::regclass) is distinct from true then
    raise exception 'FAIL documents: metadata RLS is disabled';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"5d500000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
do $$
declare v_first uuid; v_second uuid; v_rows jsonb; v_count integer;
begin
  -- A branch manager can upload only within their branch.
  insert into storage.objects(bucket_id, name, owner, metadata)
  values ('hr-employee-documents', '6d500000-0000-4000-8000-000000000003/11111111-1111-4111-8111-111111111111.pdf', auth.uid(), '{"mimetype":"application/pdf","size":128}'::jsonb);
  if not exists (select 1 from storage.objects where bucket_id = 'hr-employee-documents'
      and name = '6d500000-0000-4000-8000-000000000003/11111111-1111-4111-8111-111111111111.pdf') then
    raise exception 'FAIL documents: authorized same-branch upload was hidden';
  end if;
  begin
    insert into storage.objects(bucket_id, name, owner, metadata)
    values ('hr-employee-documents', '6d500000-0000-4000-8000-000000000004/22222222-2222-4222-8222-222222222222.pdf', auth.uid(), '{"mimetype":"application/pdf","size":128}'::jsonb);
    raise exception 'FAIL documents: branch manager uploaded outside scope';
  exception when insufficient_privilege then null;
  end;
  if exists (select 1 from storage.objects where bucket_id = 'hr-employee-documents'
      and name = '6d500000-0000-4000-8000-000000000004/22222222-2222-4222-8222-222222222222.pdf') then
    raise exception 'FAIL documents: branch manager uploaded outside scope';
  end if;

  v_rows := public.admin_hr_register_employee_document(
    '6d500000-0000-4000-8000-000000000003', 'employment_contract', 'Employment contract',
    'contract.pdf', 'application/pdf', 128,
    '6d500000-0000-4000-8000-000000000003/11111111-1111-4111-8111-111111111111.pdf',
    '2027-12-31', 'DOC-TEST-1');
  v_first := (v_rows -> 'document' ->> 'id')::uuid;
  if (v_rows -> 'document' ->> 'version_no')::int is distinct from 1 then
    raise exception 'FAIL documents: first document version is %', v_rows;
  end if;

  insert into storage.objects(bucket_id, name, owner, metadata)
  values ('hr-employee-documents', '6d500000-0000-4000-8000-000000000003/33333333-3333-4333-8333-333333333333.pdf', auth.uid(), '{"mimetype":"application/pdf","size":256}'::jsonb);
  v_rows := public.admin_hr_register_employee_document(
    '6d500000-0000-4000-8000-000000000003', 'employment_contract', 'Employment contract',
    'contract-v2.pdf', 'application/pdf', 256,
    '6d500000-0000-4000-8000-000000000003/33333333-3333-4333-8333-333333333333.pdf',
    '2028-12-31', 'DOC-TEST-2');
  v_second := (v_rows -> 'document' ->> 'id')::uuid;
  if (v_rows -> 'document' ->> 'version_no')::int is distinct from 2
     or (v_rows -> 'document' ->> 'supersedes_id')::uuid is distinct from v_first then
    raise exception 'FAIL documents: second version did not supersede first: %', v_rows;
  end if;
  if not exists (select 1 from storage.objects where bucket_id='hr-employee-documents'
      and name='6d500000-0000-4000-8000-000000000003/11111111-1111-4111-8111-111111111111.pdf') then
    raise exception 'FAIL documents: the prior version was not retained';
  end if;
  delete from storage.objects where bucket_id='hr-employee-documents'
    and name='6d500000-0000-4000-8000-000000000003/11111111-1111-4111-8111-111111111111.pdf';
  if not exists (select 1 from storage.objects where bucket_id='hr-employee-documents'
      and name='6d500000-0000-4000-8000-000000000003/11111111-1111-4111-8111-111111111111.pdf') then
    raise exception 'FAIL documents: a registered version was deleted from private Storage';
  end if;
  perform public.admin_hr_employee_document_access(v_second);
  perform public.admin_hr_archive_employee_document(v_second);
  v_rows := public.admin_hr_employee_documents('6d500000-0000-4000-8000-000000000003');
  select count(*) into v_count from jsonb_array_elements(v_rows -> 'documents');
  if v_count is distinct from 2 then raise exception 'FAIL documents: history missing %', v_rows; end if;
  if not exists (select 1 from jsonb_array_elements(v_rows -> 'documents') d
      where d ->> 'id' = v_first::text and d ->> 'status' = 'superseded')
     or not exists (select 1 from jsonb_array_elements(v_rows -> 'documents') d
      where d ->> 'id' = v_second::text and d ->> 'status' = 'archived') then
    raise exception 'FAIL documents: archive/version history is inconsistent: %', v_rows;
  end if;
  perform set_config('test.hr_document_ids', v_first::text || ',' || v_second::text, true);
  if exists (select 1 from storage.objects where bucket_id='hr-employee-documents'
      and name='6d500000-0000-4000-8000-000000000004/44444444-4444-4444-8444-444444444444.pdf') then
    raise exception 'FAIL documents: branch-scoped read exposed another employee object';
  end if;

  -- A user without HR employee permission cannot read metadata or the object.
  perform set_config('request.jwt.claims',
    '{"sub":"5d500000-0000-4000-8000-000000000005","role":"authenticated","aud":"authenticated"}', true);
  if (select count(*) from storage.objects where bucket_id='hr-employee-documents') is distinct from 0 then
    raise exception 'FAIL documents: cashier can read private HR objects';
  end if;
  begin
    perform public.admin_hr_employee_documents('6d500000-0000-4000-8000-000000000003');
    raise exception 'FAIL documents: cashier read the employee document index';
  exception when others then
    if sqlstate <> '42501' then raise; end if;
  end;

  -- A different branch manager cannot list, open, or archive another branch file.
  perform set_config('request.jwt.claims',
    '{"sub":"5d500000-0000-4000-8000-000000000006","role":"authenticated","aud":"authenticated"}', true);
  begin
    perform public.admin_hr_employee_documents('6d500000-0000-4000-8000-000000000003');
    raise exception 'FAIL documents: out-of-scope manager listed documents';
  exception when others then
    if sqlstate <> '42501' then raise; end if;
  end;
  begin
    perform public.admin_hr_employee_document_access(v_first);
    raise exception 'FAIL documents: out-of-scope manager opened document';
  exception when others then
    if sqlstate <> '42501' then raise; end if;
  end;
end $$;

reset role;

do $$
declare v_first uuid; v_second uuid;
begin
  v_first := split_part(current_setting('test.hr_document_ids'), ',', 1)::uuid;
  v_second := split_part(current_setting('test.hr_document_ids'), ',', 2)::uuid;
  if (select count(*) from hr.employee_document_events where document_id in (v_first, v_second)) is distinct from 4
     or (select status from hr.employee_documents where id = v_second) is distinct from 'archived' then
    raise exception 'FAIL documents: immutable access/upload/archive audit is incomplete';
  end if;
end $$;

rollback;
