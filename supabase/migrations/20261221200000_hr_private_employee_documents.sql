-- Private employee documents with immutable version history and scoped access.
-- Documents remain private in Storage; no public URL is persisted or returned.

create table if not exists hr.employee_documents (
  id uuid primary key default extensions.gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  document_key text not null check (document_key ~ '^[a-z][a-z0-9_]{0,39}$'),
  version_no integer not null check (version_no > 0),
  title text not null check (length(btrim(title)) between 1 and 160),
  file_name text not null check (length(btrim(file_name)) between 1 and 255),
  content_type text not null check (content_type in (
    'application/pdf', 'image/jpeg', 'image/png'
  )),
  size_bytes bigint not null check (size_bytes between 1 and 10485760),
  storage_path text not null unique,
  expires_on date,
  source_reference text not null default '' check (length(source_reference) <= 300),
  status text not null default 'active'
    check (status in ('active', 'superseded', 'archived')),
  supersedes_id uuid references hr.employee_documents(id) on delete restrict,
  uploaded_by uuid not null references identity.staff_members(id) on delete restrict,
  uploaded_at timestamptz not null default now(),
  archived_by uuid references identity.staff_members(id) on delete restrict,
  archived_at timestamptz,
  constraint hr_employee_documents_version_uq unique (staff_id, document_key, version_no),
  constraint hr_employee_documents_archive_fields check (
    (status = 'archived' and archived_at is not null and archived_by is not null)
    or (status <> 'archived' and archived_at is null and archived_by is null)
  ),
  constraint hr_employee_documents_supersedes_staff_fk check (
    supersedes_id is null or supersedes_id <> id
  )
);

-- Production already has hr.employee_documents under the deployed category /
-- object_path contract. CREATE TABLE IF NOT EXISTS does not add the local
-- version fields when that table exists, so add only the two fields needed by
-- the indexes and let the later deployed-contract bridge backfill metadata.
alter table hr.employee_documents
  add column if not exists document_key text,
  add column if not exists version_no integer;

create unique index if not exists uq_hr_employee_documents_active_key
  on hr.employee_documents(staff_id, document_key) where status = 'active';
create index if not exists ix_hr_employee_documents_staff_history
  on hr.employee_documents(staff_id, document_key, version_no desc);

create table if not exists hr.employee_document_events (
  id bigint generated always as identity primary key,
  document_id uuid not null references hr.employee_documents(id) on delete restrict,
  action text not null check (action in ('uploaded', 'replaced', 'viewed', 'archived')),
  actor_id uuid not null references identity.staff_members(id) on delete restrict,
  occurred_at timestamptz not null default now()
);
create index if not exists ix_hr_employee_document_events_document
  on hr.employee_document_events(document_id, occurred_at desc);

alter table hr.employee_documents enable row level security;
alter table hr.employee_document_events enable row level security;
revoke all on hr.employee_documents, hr.employee_document_events
  from public, anon, authenticated;
grant all on hr.employee_documents, hr.employee_document_events to service_role;
revoke all on sequence hr.employee_document_events_id_seq
  from public, anon, authenticated;
grant all on sequence hr.employee_document_events_id_seq to service_role;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'hr-employee-documents', 'hr-employee-documents', false, 10485760,
  array['application/pdf', 'image/jpeg', 'image/png']::text[]
)
on conflict (id) do update
  set name = excluded.name,
      public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create or replace function hr.employee_document_storage_allowed(
  p_object_path text,
  p_staff_id text,
  p_write boolean,
  p_unregistered_only boolean default false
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
  if p_staff_id !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     or auth.uid() is null then
    return false;
  end if;
  v_staff_id := p_staff_id::uuid;
  if p_object_path !~ ('^' || v_staff_id::text || '/[0-9a-fA-F-]{36}\.(pdf|jpg|jpeg|png)$') then
    return false;
  end if;
  v_me := hr.my_staff_id();
  if v_me is null or not hr.can_access_staff(v_staff_id) then
    return false;
  end if;
  if p_write then
    if not identity.has_permission('hr.employee.write') then return false; end if;
  elsif v_me <> v_staff_id and not identity.has_permission('hr.employee.read') then
    return false;
  end if;
  if p_unregistered_only and exists (
    select 1 from hr.employee_documents d
     where d.storage_path = p_object_path
  ) then
    return false;
  end if;
  return true;
exception when others then
  return false;
end;
$fn$;
revoke all on function hr.employee_document_storage_allowed(text, text, boolean, boolean)
  from public, anon;
grant execute on function hr.employee_document_storage_allowed(text, text, boolean, boolean)
  to authenticated;

drop policy if exists hr_employee_document_read on storage.objects;
create policy hr_employee_document_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'hr-employee-documents'
    and hr.employee_document_storage_allowed(name, (storage.foldername(name))[1], false, false)
  );

drop policy if exists hr_employee_document_upload on storage.objects;
create policy hr_employee_document_upload on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'hr-employee-documents'
    and hr.employee_document_storage_allowed(name, (storage.foldername(name))[1], true, false)
  );

-- Permit cleanup of an object whose metadata registration failed. Registered
-- documents cannot be removed from Storage through a client role.
drop policy if exists hr_employee_document_unregistered_cleanup on storage.objects;
create policy hr_employee_document_unregistered_cleanup on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'hr-employee-documents'
    and hr.employee_document_storage_allowed(name, (storage.foldername(name))[1], true, true)
  );

create or replace function public.admin_hr_employee_documents(p_staff_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_rows jsonb;
begin
  v_me := hr.require_staff();
  if v_me <> p_staff_id then
    perform hr.require_permission('hr.employee.read');
    perform hr.assert_staff_access(p_staff_id);
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', d.id,
    'staff_id', d.staff_id,
    'document_key', d.document_key,
    'version_no', d.version_no,
    'title', d.title,
    'file_name', d.file_name,
    'content_type', d.content_type,
    'size_bytes', d.size_bytes,
    'expires_on', d.expires_on,
    'source_reference', d.source_reference,
    'status', d.status,
    'supersedes_id', d.supersedes_id,
    'uploaded_at', d.uploaded_at,
    'uploaded_by', d.uploaded_by,
    'uploaded_by_name', uploader.full_name,
    'archived_at', d.archived_at,
    'archived_by', d.archived_by,
    'archived_by_name', archiver.full_name
  ) order by d.document_key, d.version_no desc), '[]'::jsonb)
    into v_rows
    from hr.employee_documents d
    join identity.staff_members uploader on uploader.id = d.uploaded_by
    left join identity.staff_members archiver on archiver.id = d.archived_by
   where d.staff_id = p_staff_id;
  return jsonb_build_object('documents', v_rows);
end;
$fn$;

create or replace function public.admin_hr_register_employee_document(
  p_staff_id uuid,
  p_document_key text,
  p_title text,
  p_file_name text,
  p_content_type text,
  p_size_bytes bigint,
  p_storage_path text,
  p_expires_on date default null,
  p_source_reference text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_latest hr.employee_documents%rowtype;
  v_version integer;
  v_document hr.employee_documents%rowtype;
begin
  v_me := hr.require_permission('hr.employee.write');
  perform hr.assert_staff_access(p_staff_id);
  if p_document_key !~ '^[a-z][a-z0-9_]{0,39}$'
     or p_content_type not in ('application/pdf', 'image/jpeg', 'image/png')
     or lower(p_file_name) !~ '\.(pdf|jpg|jpeg|png)$'
     or (p_content_type = 'application/pdf' and lower(p_file_name) !~ '\.pdf$')
     or (p_content_type = 'image/jpeg' and lower(p_file_name) !~ '\.(jpg|jpeg)$')
     or (p_content_type = 'image/png' and lower(p_file_name) !~ '\.png$')
     or p_size_bytes not between 1 and 10485760
     or p_storage_path !~ ('^' || p_staff_id::text || '/[0-9a-fA-F-]{36}\.(pdf|jpg|jpeg|png)$')
     or length(btrim(coalesce(p_title, ''))) not between 1 and 160
     or length(coalesce(p_source_reference, '')) > 300 then
    raise exception 'invalid employee document metadata' using errcode = '22023';
  end if;
  if not exists (
    select 1 from storage.objects o
     where o.bucket_id = 'hr-employee-documents'
       and o.name = p_storage_path
       and o.owner = auth.uid()
  ) then
    raise exception 'uploaded employee document is unavailable' using errcode = '23503';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(
    p_staff_id::text || ':' || p_document_key, 0));
  select * into v_latest
    from hr.employee_documents d
   where d.staff_id = p_staff_id
     and d.document_key = p_document_key
     and d.status = 'active'
   for update;
  select coalesce(max(d.version_no), 0) + 1 into v_version
    from hr.employee_documents d
   where d.staff_id = p_staff_id and d.document_key = p_document_key;
  if v_latest.id is not null then
    update hr.employee_documents set status = 'superseded' where id = v_latest.id;
  end if;
  insert into hr.employee_documents (
    staff_id, document_key, version_no, title, file_name, content_type,
    size_bytes, storage_path, expires_on, source_reference, supersedes_id, uploaded_by
  ) values (
    p_staff_id, p_document_key, v_version, btrim(p_title), btrim(p_file_name),
    p_content_type, p_size_bytes, p_storage_path, p_expires_on,
    btrim(coalesce(p_source_reference, '')), v_latest.id, v_me
  ) returning * into v_document;
  insert into hr.employee_document_events(document_id, action, actor_id)
    values (v_document.id, case when v_latest.id is null then 'uploaded' else 'replaced' end, v_me);
  return jsonb_build_object('document', jsonb_build_object(
    'id', v_document.id, 'staff_id', v_document.staff_id,
    'document_key', v_document.document_key, 'version_no', v_document.version_no,
    'title', v_document.title, 'file_name', v_document.file_name,
    'content_type', v_document.content_type, 'size_bytes', v_document.size_bytes,
    'expires_on', v_document.expires_on, 'source_reference', v_document.source_reference,
    'status', v_document.status, 'supersedes_id', v_document.supersedes_id,
    'uploaded_at', v_document.uploaded_at, 'uploaded_by', v_document.uploaded_by
  ));
end;
$fn$;

create or replace function public.admin_hr_employee_document_access(p_document_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_doc hr.employee_documents%rowtype;
begin
  v_me := hr.require_staff();
  select * into v_doc from hr.employee_documents where id = p_document_id;
  if v_doc.id is null then raise exception 'document not found' using errcode = 'P0002'; end if;
  if v_me <> v_doc.staff_id then
    perform hr.require_permission('hr.employee.read');
    perform hr.assert_staff_access(v_doc.staff_id);
  end if;
  insert into hr.employee_document_events(document_id, action, actor_id)
    values (v_doc.id, 'viewed', v_me);
  return jsonb_build_object(
    'storage_path', v_doc.storage_path,
    'file_name', v_doc.file_name,
    'content_type', v_doc.content_type,
    'status', v_doc.status
  );
end;
$fn$;

create or replace function public.admin_hr_archive_employee_document(p_document_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_doc hr.employee_documents%rowtype;
begin
  v_me := hr.require_permission('hr.employee.write');
  select * into v_doc from hr.employee_documents where id = p_document_id for update;
  if v_doc.id is null then raise exception 'document not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_doc.staff_id);
  if v_doc.status <> 'active' then
    raise exception 'only the active document version can be archived' using errcode = '23514';
  end if;
  update hr.employee_documents
     set status = 'archived', archived_by = v_me, archived_at = now()
   where id = v_doc.id returning * into v_doc;
  insert into hr.employee_document_events(document_id, action, actor_id)
    values (v_doc.id, 'archived', v_me);
  return jsonb_build_object('id', v_doc.id, 'status', v_doc.status,
                            'archived_at', v_doc.archived_at);
end;
$fn$;

revoke all on function public.admin_hr_employee_documents(uuid) from public, anon;
revoke all on function public.admin_hr_register_employee_document(
  uuid, text, text, text, text, bigint, text, date, text
) from public, anon;
revoke all on function public.admin_hr_employee_document_access(uuid) from public, anon;
revoke all on function public.admin_hr_archive_employee_document(uuid) from public, anon;
grant execute on function public.admin_hr_employee_documents(uuid) to authenticated;
grant execute on function public.admin_hr_register_employee_document(
  uuid, text, text, text, text, bigint, text, date, text
) to authenticated;
grant execute on function public.admin_hr_employee_document_access(uuid) to authenticated;
grant execute on function public.admin_hr_archive_employee_document(uuid) to authenticated;

comment on table hr.employee_documents is
  'Private employee document metadata. Objects remain in the non-public Storage bucket; versions are retained.';
comment on table hr.employee_document_events is
  'Append-only HR document upload, replacement, access, and archive audit events.';
