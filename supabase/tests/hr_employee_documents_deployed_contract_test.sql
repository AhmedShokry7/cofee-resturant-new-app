-- Deployed employee-document RPC and private Storage contract.
-- Synthetic actors and objects roll back with the transaction.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('4d600000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'DOC-LIVE-A', 'فرع مستندات', 'Document Contract A', 'addr', true, '{}'::jsonb),
  ('4d600000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'DOC-LIVE-B', 'فرع آخر', 'Document Contract B', 'addr', true, '{}'::jsonb);

insert into auth.users (id, email) values
  ('5d600000-0000-4000-8000-000000000001', 'doc-live-owner@test.local'),
  ('5d600000-0000-4000-8000-000000000002', 'doc-live-manager-a@test.local'),
  ('5d600000-0000-4000-8000-000000000003', 'doc-live-target-a@test.local'),
  ('5d600000-0000-4000-8000-000000000004', 'doc-live-target-b@test.local'),
  ('5d600000-0000-4000-8000-000000000005', 'doc-live-cashier@test.local'),
  ('5d600000-0000-4000-8000-000000000006', 'doc-live-manager-b@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('6d600000-0000-4000-8000-000000000001', '5d600000-0000-4000-8000-000000000001', 'active', 'Document Owner', 'doc-live-owner@test.local'),
  ('6d600000-0000-4000-8000-000000000002', '5d600000-0000-4000-8000-000000000002', 'active', 'Document Manager A', 'doc-live-manager-a@test.local'),
  ('6d600000-0000-4000-8000-000000000003', '5d600000-0000-4000-8000-000000000003', 'active', 'Employee A', 'doc-live-target-a@test.local'),
  ('6d600000-0000-4000-8000-000000000004', '5d600000-0000-4000-8000-000000000004', 'active', 'Employee B', 'doc-live-target-b@test.local'),
  ('6d600000-0000-4000-8000-000000000005', '5d600000-0000-4000-8000-000000000005', 'active', 'Document Cashier', 'doc-live-cashier@test.local'),
  ('6d600000-0000-4000-8000-000000000006', '5d600000-0000-4000-8000-000000000006', 'active', 'Document Manager B', 'doc-live-manager-b@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000001', r.id, null from identity.roles r where r.code = 'owner';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000002', r.id, '4d600000-0000-4000-8000-000000000001' from identity.roles r where r.code = 'branch_manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000003', r.id, '4d600000-0000-4000-8000-000000000001' from identity.roles r where r.code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000004', r.id, '4d600000-0000-4000-8000-000000000002' from identity.roles r where r.code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000005', r.id, '4d600000-0000-4000-8000-000000000001' from identity.roles r where r.code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000006', r.id, '4d600000-0000-4000-8000-000000000002' from identity.roles r where r.code = 'branch_manager';

insert into storage.objects(bucket_id, name, owner, metadata)
values (
  'hr-private-documents',
  '6d600000-0000-4000-8000-000000000004/44444444-4444-4444-8444-444444444444',
  '5d600000-0000-4000-8000-000000000006',
  '{"mimetype":"application/pdf","size":128}'::jsonb
);

do $$
begin
  if (select public from storage.buckets where id = 'hr-private-documents') is distinct from false
     or (select file_size_limit from storage.buckets where id = 'hr-private-documents') is distinct from 20971520 then
    raise exception 'FAIL deployed documents: private bucket contract is incorrect';
  end if;
  if has_table_privilege('authenticated', 'hr.employee_documents', 'select')
     or has_table_privilege('authenticated', 'hr.employee_document_events', 'select') then
    raise exception 'FAIL deployed documents: direct metadata access is granted';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"5d600000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);

do $$
declare
  v_first jsonb;
  v_second jsonb;
  v_cancel jsonb;
  v_first_id uuid;
  v_second_id uuid;
  v_cancel_id uuid;
  v_first_path text;
  v_second_path text;
  v_cancel_path text;
  v_orphan_path text := '6d600000-0000-4000-8000-000000000003/77777777-7777-4777-8777-777777777777';
  v_rows jsonb;
  v_access jsonb;
  v_count integer;
begin
  begin
    perform public.admin_hr_begin_employee_document(
      '6d600000-0000-4000-8000-000000000004', 'Cross branch', 'identity', null,
      'application/pdf', 128);
    raise exception 'FAIL deployed documents: branch manager started an out-of-scope upload';
  exception when others then
    if sqlstate is distinct from '42501' then raise; end if;
  end;

  v_first := public.admin_hr_begin_employee_document(
    '6d600000-0000-4000-8000-000000000003', 'Employment contract', 'employment_contract', null,
    'application/pdf', 128);
  v_first_id := (v_first ->> 'id')::uuid;
  v_first_path := v_first ->> 'object_path';
  if v_first ->> 'bucket' is distinct from 'hr-private-documents'
     or v_first_path is distinct from '6d600000-0000-4000-8000-000000000003/' || v_first_id::text then
    raise exception 'FAIL deployed documents: invalid upload ticket %', v_first;
  end if;
  if jsonb_array_length(public.admin_hr_employee_documents('6d600000-0000-4000-8000-000000000003')) is distinct from 0 then
    raise exception 'FAIL deployed documents: uploading metadata leaked into the employee list';
  end if;
  v_second := public.admin_hr_begin_employee_document(
    '6d600000-0000-4000-8000-000000000003', 'Employment contract replacement', 'employment_contract', null,
    'application/pdf', 256);
  v_second_id := (v_second ->> 'id')::uuid;
  v_second_path := v_second ->> 'object_path';
  begin
    insert into storage.objects(bucket_id, name, owner, metadata)
    values ('hr-private-documents', v_orphan_path, auth.uid(), '{"mimetype":"application/pdf","size":128}'::jsonb);
    raise exception 'FAIL deployed documents: a manager inserted an object without an upload reservation';
  exception when others then
    if sqlstate is distinct from '42501' then raise; end if;
  end;

  insert into storage.objects(bucket_id, name, owner, metadata)
  values ('hr-private-documents', v_first_path, auth.uid(), '{"mimetype":"application/pdf","size":127}'::jsonb);
  begin
    perform public.admin_hr_complete_employee_document(v_first_id);
    raise exception 'FAIL deployed documents: mismatched Storage size completed';
  exception when others then
    if sqlstate is distinct from 'P0002' then raise; end if;
  end;
  delete from storage.objects where bucket_id = 'hr-private-documents' and name = v_first_path;

  insert into storage.objects(bucket_id, name, owner, metadata)
  values ('hr-private-documents', v_second_path, auth.uid(), '{"mimetype":"application/pdf","size":256}'::jsonb);
  perform public.admin_hr_complete_employee_document(v_second_id);
  insert into storage.objects(bucket_id, name, owner, metadata)
  values ('hr-private-documents', v_first_path, auth.uid(), '{"mimetype":"application/pdf","size":128}'::jsonb);
  perform public.admin_hr_complete_employee_document(v_first_id);

  v_rows := public.admin_hr_employee_documents('6d600000-0000-4000-8000-000000000003');
  if jsonb_typeof(v_rows) is distinct from 'array'
     or jsonb_array_length(v_rows) is distinct from 2 then
    raise exception 'FAIL deployed documents: list must return a two-row JSON array, got %', v_rows;
  end if;
  if not exists (select 1 from jsonb_array_elements(v_rows) d
      where d ->> 'id' = v_first_id::text and d ->> 'version_no' = '1' and d ->> 'status' = 'superseded')
     or not exists (select 1 from jsonb_array_elements(v_rows) d
      where d ->> 'id' = v_second_id::text and d ->> 'version_no' = '2'
        and d ->> 'status' = 'ready' and d ->> 'supersedes_id' = v_first_id::text) then
    raise exception 'FAIL deployed documents: explicit version history is inconsistent: %', v_rows;
  end if;
  select count(*) into v_count from jsonb_array_elements(v_rows) d
   where d ->> 'category' = 'employment_contract' and d ->> 'status' = 'ready';
  if v_count is distinct from 1 then
    raise exception 'FAIL deployed documents: exact ready-version count was %', v_count;
  end if;
  select count(*) into v_count from storage.objects
   where bucket_id = 'hr-private-documents'
     and name like '6d600000-0000-4000-8000-000000000003/%';
  if v_count is distinct from 2 then
    raise exception 'FAIL deployed documents: same-branch Storage read count was %', v_count;
  end if;

  v_access := public.admin_hr_employee_document_path(v_second_id);
  if v_access ->> 'bucket' is distinct from 'hr-private-documents'
     or v_access ->> 'object_path' is distinct from v_second_path then
    raise exception 'FAIL deployed documents: path RPC returned the wrong object';
  end if;
  perform public.admin_hr_set_employee_document_expiry(v_second_id, '2027-12-31');
  perform public.admin_hr_archive_employee_document(v_second_id);
  v_rows := public.admin_hr_employee_documents('6d600000-0000-4000-8000-000000000003');
  if not exists (select 1 from jsonb_array_elements(v_rows) d
      where d ->> 'id' = v_second_id::text and d ->> 'status' = 'archived'
        and d ->> 'expires_on' = '2027-12-31') then
    raise exception 'FAIL deployed documents: archive/expiry state did not reconcile: %', v_rows;
  end if;
  begin
    perform public.admin_hr_employee_document_path(v_second_id);
    raise exception 'FAIL deployed documents: archived file remained openable';
  exception when others then
    if sqlstate is distinct from 'P0002' then raise; end if;
  end;

  v_cancel := public.admin_hr_begin_employee_document(
    '6d600000-0000-4000-8000-000000000003', 'Identity', 'identity', null,
    'image/jpeg', 128);
  v_cancel_id := (v_cancel ->> 'id')::uuid;
  v_cancel_path := v_cancel ->> 'object_path';
  insert into storage.objects(bucket_id, name, owner, metadata)
  values ('hr-private-documents', v_cancel_path, auth.uid(), '{"mimetype":"image/jpeg","size":128}'::jsonb);
  delete from storage.objects where bucket_id = 'hr-private-documents' and name = v_cancel_path;
  perform public.admin_hr_cancel_employee_document_upload(v_cancel_id);
  v_rows := public.admin_hr_employee_documents('6d600000-0000-4000-8000-000000000003');
  if not exists (select 1 from jsonb_array_elements(v_rows) d
      where d ->> 'id' = v_cancel_id::text and d ->> 'status' = 'archived') then
    raise exception 'FAIL deployed documents: cancelled upload was not retained as archived history';
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"5d600000-0000-4000-8000-000000000006","role":"authenticated","aud":"authenticated"}', true);
  begin
    perform public.admin_hr_employee_documents('6d600000-0000-4000-8000-000000000003');
    raise exception 'FAIL deployed documents: other-branch manager read employee documents';
  exception when others then
    if sqlstate is distinct from '42501' then raise; end if;
  end;
  if exists (
    select 1 from storage.objects
     where bucket_id = 'hr-private-documents' and name like '6d600000-0000-4000-8000-000000000003/%'
  ) then
    raise exception 'FAIL deployed documents: Storage leaked another branch objects';
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"5d600000-0000-4000-8000-000000000005","role":"authenticated","aud":"authenticated"}', true);
  begin
    perform public.admin_hr_employee_documents('6d600000-0000-4000-8000-000000000003');
    raise exception 'FAIL deployed documents: cashier read document metadata';
  exception when others then
    if sqlstate is distinct from '42501' then raise; end if;
  end;
end $$;

rollback;
