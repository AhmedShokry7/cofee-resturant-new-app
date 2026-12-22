-- Add the currently deployed private-document RPC shape without discarding the
-- local versioned metadata contract. This migration is forward-only: legacy
-- bucket rows keep their original bucket/path; new uploads use the 20 MiB live
-- bucket and two-phase API.

alter table hr.employee_documents
  add column if not exists contract_id uuid,
  add column if not exists category text,
  add column if not exists bucket_id text default 'hr-private-documents',
  add column if not exists object_path text,
  add column if not exists created_by uuid,
  add column if not exists created_at timestamptz,
  add column if not exists archived_by uuid,
  add column if not exists archived_at timestamptz,
  add column if not exists document_key text,
  add column if not exists version_no integer,
  add column if not exists file_name text,
  add column if not exists storage_path text,
  add column if not exists source_reference text default '',
  add column if not exists supersedes_id uuid,
  add column if not exists uploaded_by uuid,
  add column if not exists uploaded_at timestamptz;

update hr.employee_documents d
   set category = coalesce(nullif(btrim(d.category), ''), d.document_key, 'other'),
       bucket_id = case
         when d.storage_path is not null and d.object_path is null
           then 'hr-employee-documents'
         else coalesce(nullif(d.bucket_id, ''), 'hr-private-documents')
       end,
       object_path = coalesce(d.object_path, d.storage_path),
       storage_path = coalesce(d.storage_path, d.object_path),
       document_key = coalesce(
         nullif(btrim(d.document_key), ''),
         nullif(left(regexp_replace(lower(coalesce(d.category, 'other')), '[^a-z0-9_]+', '_', 'g'), 40), ''),
         'other'
       ),
       created_by = coalesce(d.created_by, d.uploaded_by),
       uploaded_by = coalesce(d.uploaded_by, d.created_by),
       created_at = coalesce(d.created_at, d.uploaded_at, now()),
       uploaded_at = coalesce(d.uploaded_at, d.created_at, now()),
       file_name = coalesce(
         nullif(btrim(d.file_name), ''),
         left(btrim(d.title) || '.' || case d.content_type
           when 'application/pdf' then 'pdf'
           when 'image/jpeg' then 'jpg'
           when 'image/png' then 'png'
           else 'file'
         end, 255)
       ),
       source_reference = coalesce(d.source_reference, '')
 where d.category is null
    or d.bucket_id is null
    or d.object_path is null
    or d.storage_path is null
    or d.document_key is null
    or d.created_at is null
    or d.uploaded_at is null
    or d.file_name is null
    or d.created_by is null
    or d.uploaded_by is null
    or d.source_reference is null;

alter table hr.employee_documents
  alter column category set default 'other',
  alter column category set not null,
  alter column bucket_id set default 'hr-private-documents',
  alter column bucket_id set not null,
  alter column object_path set not null,
  alter column created_at set default now(),
  alter column created_at set not null,
  alter column document_key set default 'other',
  alter column document_key set not null,
  alter column file_name set not null,
  alter column storage_path set not null,
  alter column source_reference set default '',
  alter column source_reference set not null,
  alter column uploaded_at set default now(),
  alter column uploaded_at set not null;

alter table hr.employee_documents
  drop constraint if exists employee_documents_size_bytes_check,
  drop constraint if exists employee_documents_status_check,
  drop constraint if exists hr_employee_documents_remote_size_check,
  drop constraint if exists hr_employee_documents_remote_status_check;

alter table hr.employee_documents
  add constraint hr_employee_documents_remote_size_check
    check (size_bytes between 1 and 20971520),
  add constraint hr_employee_documents_remote_status_check
    check (status in ('uploading', 'ready', 'active', 'superseded', 'archived'));

-- The deployed document RPCs use these two permission keys. Keep existing
-- names/descriptions if they already exist and mirror the observed manager
-- role grants for clean installations that only have the earlier HR matrix.
insert into identity.permissions (code, name_ar, name_en, description) values
  ('hr.operations.read', 'عرض عمليات الموارد البشرية', 'Read HR operations',
   'Read employee operational records and documents within assigned scope.'),
  ('hr.operations.manage', 'إدارة عمليات الموارد البشرية', 'Manage HR operations',
   'Create and maintain employee operational records and documents within assigned scope.')
on conflict (code) do nothing;

insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
  from identity.roles r
  join identity.permissions p on p.code in ('hr.operations.read', 'hr.operations.manage')
 where r.code in ('manager', 'branch_manager')
on conflict do nothing;

create unique index if not exists uq_hr_employee_documents_object_path
  on hr.employee_documents(object_path);
create unique index if not exists uq_hr_employee_documents_version_bridge
  on hr.employee_documents(staff_id, document_key, version_no)
  where version_no is not null;
create index if not exists ix_hr_employee_documents_staff_created_bridge
  on hr.employee_documents(staff_id, created_at desc, id desc);

create table if not exists hr.employee_document_events (
  id bigint generated always as identity primary key,
  document_id uuid not null references hr.employee_documents(id) on delete restrict,
  action text not null check (action in ('uploaded', 'replaced', 'viewed', 'archived')),
  actor_id uuid not null references identity.staff_members(id) on delete restrict,
  occurred_at timestamptz not null default now()
);
create index if not exists ix_hr_employee_document_events_document
  on hr.employee_document_events(document_id, occurred_at desc);

-- Keep old local register calls and the deployed contract in sync while old
-- metadata remains in the private bucket where it was originally stored.
create or replace function hr.sync_employee_document_contract_columns()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if nullif(btrim(new.category), '') is null
     or (new.category = 'other' and nullif(btrim(new.document_key), '') is not null) then
    new.category := coalesce(nullif(btrim(new.document_key), ''), 'other');
  end if;
  new.document_key := coalesce(
    nullif(btrim(new.document_key), ''),
    nullif(left(regexp_replace(lower(new.category), '[^a-z0-9_]+', '_', 'g'), 40), ''),
    'other'
  );
  if new.object_path is null then
    new.object_path := coalesce(new.storage_path, new.staff_id::text || '/' || new.id::text);
  end if;
  if new.storage_path is null then new.storage_path := new.object_path; end if;
  if tg_op = 'INSERT' and new.object_path ~* '\.(pdf|jpg|jpeg|png)$' then
    new.bucket_id := 'hr-employee-documents';
  else
    new.bucket_id := coalesce(new.bucket_id, 'hr-private-documents');
  end if;
  new.created_by := coalesce(new.created_by, new.uploaded_by);
  new.uploaded_by := coalesce(new.uploaded_by, new.created_by);
  new.created_at := coalesce(new.created_at, new.uploaded_at, now());
  new.uploaded_at := coalesce(new.uploaded_at, new.created_at, now());
  new.file_name := coalesce(nullif(btrim(new.file_name), ''), left(btrim(new.title) || '.' || case new.content_type
    when 'application/pdf' then 'pdf'
    when 'image/jpeg' then 'jpg'
    when 'image/png' then 'png'
    else 'file'
  end, 255));
  new.source_reference := coalesce(new.source_reference, '');
  return new;
end;
$fn$;

drop trigger if exists hr_employee_document_contract_sync on hr.employee_documents;
create trigger hr_employee_document_contract_sync
before insert or update on hr.employee_documents
for each row execute function hr.sync_employee_document_contract_columns();
revoke all on function hr.sync_employee_document_contract_columns()
  from public, anon, authenticated;

alter table hr.employee_documents enable row level security;
alter table hr.employee_document_events enable row level security;
revoke all on hr.employee_documents, hr.employee_document_events
  from public, anon, authenticated;
grant all on hr.employee_documents, hr.employee_document_events to service_role;
revoke all on sequence hr.employee_document_events_id_seq
  from public, anon, authenticated;
grant all on sequence hr.employee_document_events_id_seq to service_role;

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values (
  'hr-private-documents', 'hr-private-documents', false, 20971520,
  array['application/pdf', 'image/jpeg', 'image/png']::text[]
)
on conflict (id) do update
  set name = excluded.name,
      public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create or replace function hr.employee_document_live_storage_allowed(
  p_object_path text,
  p_staff_id text,
  p_write boolean,
  p_cleanup boolean default false
)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_staff_id uuid;
  v_me uuid;
begin
  if auth.uid() is null
     or p_staff_id !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     or p_object_path !~ ('^' || lower(p_staff_id) || '/[0-9a-f-]{36}$') then
    return false;
  end if;
  v_staff_id := p_staff_id::uuid;
  v_me := hr.my_staff_id();
  if v_me is null or not hr.can_access_staff(v_staff_id) then
    return false;
  end if;
  if p_write then
    if not identity.has_permission('hr.operations.manage') then return false; end if;
  elsif v_me <> v_staff_id and not identity.has_permission('hr.operations.read') then
    return false;
  end if;
  if p_cleanup and not exists (
    select 1 from hr.employee_documents d
     where d.bucket_id = 'hr-private-documents'
       and d.object_path = p_object_path
       and d.staff_id = v_staff_id
       and d.status = 'uploading'
  ) then
    return false;
  end if;
  return true;
exception when others then
  return false;
end;
$fn$;
revoke all on function hr.employee_document_live_storage_allowed(text, text, boolean, boolean)
  from public, anon;
grant execute on function hr.employee_document_live_storage_allowed(text, text, boolean, boolean)
  to authenticated;

drop policy if exists hr_private_employee_document_read on storage.objects;
create policy hr_private_employee_document_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'hr-private-documents'
    and hr.employee_document_live_storage_allowed(name, (storage.foldername(name))[1], false, false)
  );

drop policy if exists hr_private_employee_document_upload on storage.objects;
create policy hr_private_employee_document_upload on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'hr-private-documents'
    and hr.employee_document_live_storage_allowed(name, (storage.foldername(name))[1], true, true)
  );

drop policy if exists hr_private_employee_document_upload_cleanup on storage.objects;
create policy hr_private_employee_document_upload_cleanup on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'hr-private-documents'
    and hr.employee_document_live_storage_allowed(name, (storage.foldername(name))[1], true, true)
  );

create or replace function public.admin_hr_begin_employee_document(
  p_staff_id uuid,
  p_title text,
  p_category text,
  p_contract_id uuid,
  p_content_type text,
  p_size_bytes bigint
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_id uuid := extensions.gen_random_uuid();
  v_category text := left(btrim(coalesce(p_category, '')), 60);
  v_key text;
  v_title text := left(btrim(coalesce(p_title, '')), 120);
  v_path text;
  v_file_name text;
  v_version integer;
begin
  v_me := hr.require_permission('hr.operations.manage');
  perform hr.assert_staff_access(p_staff_id);
  if v_category = '' or v_title = ''
     or p_content_type not in ('application/pdf', 'image/jpeg', 'image/png')
     or p_size_bytes not between 1 and 20971520 then
    raise exception 'unsupported employee document metadata' using errcode = '22023';
  end if;
  v_key := left(trim(both '_' from regexp_replace(lower(v_category), '[^a-z0-9_]+', '_', 'g')), 40);
  if v_key = '' or v_key !~ '^[a-z]' then v_key := left('doc_' || v_key, 40); end if;
  if v_key = '' then v_key := 'document'; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_staff_id::text || ':' || v_key, 0));
  select coalesce(max(d.version_no), 0) + 1
    into v_version
    from hr.employee_documents d
   where d.staff_id = p_staff_id and d.document_key = v_key;
  v_path := p_staff_id::text || '/' || v_id::text;
  v_file_name := left(v_title || '.' || case p_content_type
    when 'application/pdf' then 'pdf'
    when 'image/jpeg' then 'jpg'
    else 'png'
  end, 255);
  insert into hr.employee_documents (
    id, staff_id, contract_id, title, category, bucket_id, object_path,
    content_type, size_bytes, status, created_by, created_at,
    document_key, version_no, file_name, storage_path, source_reference,
    uploaded_by, uploaded_at
  ) values (
    v_id, p_staff_id, p_contract_id, v_title, v_category, 'hr-private-documents', v_path,
    p_content_type, p_size_bytes, 'uploading', v_me, now(),
    v_key, v_version, v_file_name, v_path, '', v_me, now()
  );
  perform identity.audit(
    'hr.employee_document.upload_started', 'hr.employee_document', v_id, null,
    jsonb_build_object('staff_id', p_staff_id, 'category', v_category), null
  );
  return jsonb_build_object('id', v_id, 'bucket', 'hr-private-documents', 'object_path', v_path);
end;
$fn$;

create or replace function public.admin_hr_complete_employee_document(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_doc hr.employee_documents%rowtype;
  v_latest uuid;
begin
  v_me := hr.require_permission('hr.operations.manage');
  select * into v_doc from hr.employee_documents where id = p_id for update;
  if not found then raise exception 'document not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_doc.staff_id);
  if v_doc.status = 'ready' then return; end if;
  if v_doc.status <> 'uploading' then
    raise exception 'only incomplete uploads can be completed' using errcode = '55000';
  end if;
  if not exists (
    select 1 from storage.objects o
     where o.bucket_id = v_doc.bucket_id and o.name = v_doc.object_path
       and o.owner = auth.uid()
       and o.metadata ->> 'mimetype' = v_doc.content_type
       and (o.metadata ->> 'size') ~ '^[0-9]+$'
       and (o.metadata ->> 'size')::bigint = v_doc.size_bytes
  ) then
    raise exception 'uploaded object is missing or its size/type does not match the reserved upload' using errcode = 'P0002';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_doc.staff_id::text || ':' || v_doc.document_key, 0));
  select prior.id into v_latest
    from hr.employee_documents prior
   where prior.staff_id = v_doc.staff_id
     and prior.document_key = v_doc.document_key
     and prior.category = v_doc.category
     and prior.contract_id is not distinct from v_doc.contract_id
     and prior.id <> v_doc.id
     and prior.version_no < v_doc.version_no
     and prior.status <> 'uploading'
   order by prior.version_no desc, prior.created_at desc, prior.id desc
   limit 1;
  update hr.employee_documents d
     set status = 'ready', supersedes_id = v_latest
   where d.id = p_id;
  update hr.employee_documents d
     set status = 'superseded', archived_by = null, archived_at = null
   where d.staff_id = v_doc.staff_id
     and d.document_key = v_doc.document_key
     and d.category = v_doc.category
     and d.contract_id is not distinct from v_doc.contract_id
     and d.id <> p_id
     and d.status in ('ready', 'active')
     and d.version_no < v_doc.version_no;
  with chain as (
    select d.id,
           lag(d.id) over (order by d.version_no, d.created_at, d.id) as prior_id
      from hr.employee_documents d
     where d.staff_id = v_doc.staff_id
       and d.document_key = v_doc.document_key
       and d.category = v_doc.category
       and d.contract_id is not distinct from v_doc.contract_id
       and d.status <> 'uploading'
  )
  update hr.employee_documents d
     set supersedes_id = chain.prior_id
    from chain
   where d.id = chain.id
     and d.supersedes_id is distinct from chain.prior_id;
  insert into hr.employee_document_events(document_id, action, actor_id)
    values (p_id, case when v_latest is null then 'uploaded' else 'replaced' end, v_me);
  perform identity.audit(
    'hr.employee_document.uploaded', 'hr.employee_document', p_id, null,
    jsonb_build_object('staff_id', v_doc.staff_id, 'category', v_doc.category), null
  );
  select d.id into v_latest
    from hr.employee_documents d
   where d.staff_id = v_doc.staff_id
     and d.document_key = v_doc.document_key
     and d.category = v_doc.category
     and d.contract_id is not distinct from v_doc.contract_id
     and d.status in ('ready', 'active')
   order by d.version_no desc, d.created_at desc, d.id desc
   limit 1;
  if v_latest is not null then
    update hr.employee_documents d
       set status = 'superseded'
     where d.staff_id = v_doc.staff_id
       and d.document_key = v_doc.document_key
       and d.category = v_doc.category
       and d.contract_id is not distinct from v_doc.contract_id
       and d.id <> v_latest
       and d.status in ('ready', 'active');
    update hr.employee_documents set status = 'ready' where id = v_latest and status = 'active';
  end if;
end;
$fn$;

create or replace function public.admin_hr_cancel_employee_document_upload(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_me uuid; v_doc hr.employee_documents%rowtype;
begin
  v_me := hr.require_permission('hr.operations.manage');
  select * into v_doc from hr.employee_documents where id = p_id for update;
  if not found then return; end if;
  perform hr.assert_staff_access(v_doc.staff_id);
  if v_doc.status <> 'uploading' then
    raise exception 'only incomplete uploads can be cancelled' using errcode = '55000';
  end if;
  if exists (
    select 1 from storage.objects o
     where o.bucket_id = v_doc.bucket_id and o.name = v_doc.object_path
  ) then
    raise exception 'remove the incomplete storage object first' using errcode = '55000';
  end if;
  update hr.employee_documents
     set status = 'archived', archived_at = now(), archived_by = v_me
   where id = p_id;
  perform identity.audit(
    'hr.employee_document.upload_cancel', 'hr.employee_document', p_id, null,
    jsonb_build_object('staff_id', v_doc.staff_id), null
  );
end;
$fn$;

create or replace function public.admin_hr_employee_documents(p_staff_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not (identity.has_permission('hr.operations.read') or exists (
    select 1 from identity.staff_members me
     where me.id = p_staff_id and me.user_id = auth.uid()
  )) then
    raise exception 'missing permission: hr.operations.read' using errcode = '42501';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', d.id, 'staff_id', d.staff_id, 'contract_id', d.contract_id,
      'title', d.title, 'category', d.category, 'file_name', d.file_name,
      'content_type', d.content_type, 'size_bytes', d.size_bytes,
      'status', d.status, 'created_at', d.created_at,
      'expires_on', d.expires_on, 'version_no', d.version_no,
      'supersedes_id', d.supersedes_id, 'created_by', d.created_by
    ) order by d.created_at desc, d.id desc)
      from hr.employee_documents d
     where d.staff_id = p_staff_id and d.status <> 'uploading'
  ), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_hr_employee_document_path(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_doc hr.employee_documents%rowtype;
begin
  if not identity.is_staff() then raise exception 'not authenticated' using errcode = '42501'; end if;
  select * into v_doc from hr.employee_documents where id = p_id and status in ('ready', 'active');
  if not found then raise exception 'document not found' using errcode = 'P0002'; end if;
  if not (identity.has_permission('hr.operations.read') or exists (
    select 1 from identity.staff_members me
     where me.id = v_doc.staff_id and me.user_id = auth.uid()
  )) then
    raise exception 'missing permission: hr.operations.read' using errcode = '42501';
  end if;
  perform hr.assert_staff_access(v_doc.staff_id);
  insert into hr.employee_document_events(document_id, action, actor_id)
    values (v_doc.id, 'viewed', hr.require_staff());
  perform identity.audit(
    'hr.employee_document.read', 'hr.employee_document', p_id, null,
    jsonb_build_object('staff_id', v_doc.staff_id, 'category', v_doc.category), null
  );
  return jsonb_build_object('bucket', v_doc.bucket_id, 'object_path', v_doc.object_path);
end;
$fn$;

do $fn$
declare v_oid oid := to_regprocedure('public.admin_hr_archive_employee_document(uuid)');
begin
  if v_oid is not null and exists (
    select 1 from pg_proc p
     where p.oid = v_oid
       and (p.prorettype <> 'void'::regtype or p.proargnames is distinct from array['p_id']::text[])
  ) then
    execute 'drop function public.admin_hr_archive_employee_document(uuid)';
  end if;
end;
$fn$;

create or replace function public.admin_hr_archive_employee_document(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_me uuid; v_doc hr.employee_documents%rowtype;
begin
  v_me := hr.require_permission('hr.operations.manage');
  select * into v_doc from hr.employee_documents where id = p_id for update;
  if not found then raise exception 'document not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_doc.staff_id);
  if v_doc.status not in ('ready', 'active') then
    raise exception 'only complete documents can be archived' using errcode = '55000';
  end if;
  update hr.employee_documents
     set status = 'archived', archived_at = now(), archived_by = v_me
   where id = p_id;
  insert into hr.employee_document_events(document_id, action, actor_id)
    values (p_id, 'archived', v_me);
  perform identity.audit(
    'hr.employee_document.archive', 'hr.employee_document', p_id,
    jsonb_build_object('status', v_doc.status), jsonb_build_object('status', 'archived'), null
  );
end;
$fn$;

create or replace function public.admin_hr_set_employee_document_expiry(
  p_id uuid,
  p_expires_on date
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_me uuid; v_doc hr.employee_documents%rowtype;
begin
  v_me := hr.require_permission('hr.operations.manage');
  select * into v_doc from hr.employee_documents where id = p_id for update;
  if not found then raise exception 'document not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_doc.staff_id);
  if v_doc.status not in ('ready', 'active', 'archived') then
    raise exception 'document is not complete' using errcode = '55000';
  end if;
  update hr.employee_documents set expires_on = p_expires_on where id = p_id;
  perform identity.audit(
    'hr.employee_document.expiry_updated', 'hr.employee_document', p_id,
    jsonb_build_object('expires_on', v_doc.expires_on),
    jsonb_build_object('expires_on', p_expires_on), null
  );
  return jsonb_build_object('id', p_id, 'expires_on', p_expires_on);
end;
$fn$;

revoke all on function public.admin_hr_begin_employee_document(uuid, text, text, uuid, text, bigint)
  from public, anon;
revoke all on function public.admin_hr_complete_employee_document(uuid) from public, anon;
revoke all on function public.admin_hr_cancel_employee_document_upload(uuid) from public, anon;
revoke all on function public.admin_hr_employee_documents(uuid) from public, anon;
revoke all on function public.admin_hr_employee_document_path(uuid) from public, anon;
revoke all on function public.admin_hr_archive_employee_document(uuid) from public, anon;
revoke all on function public.admin_hr_set_employee_document_expiry(uuid, date) from public, anon;
grant execute on function public.admin_hr_begin_employee_document(uuid, text, text, uuid, text, bigint)
  to authenticated;
grant execute on function public.admin_hr_complete_employee_document(uuid) to authenticated;
grant execute on function public.admin_hr_cancel_employee_document_upload(uuid) to authenticated;
grant execute on function public.admin_hr_employee_documents(uuid) to authenticated;
grant execute on function public.admin_hr_employee_document_path(uuid) to authenticated;
grant execute on function public.admin_hr_archive_employee_document(uuid) to authenticated;
grant execute on function public.admin_hr_set_employee_document_expiry(uuid, date) to authenticated;

comment on table hr.employee_documents is
  'Private employee document metadata with a deployed-compatible upload lifecycle and optional explicit version history.';
