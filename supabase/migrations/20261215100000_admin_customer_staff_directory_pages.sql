-- Bounded read APIs for Admin customer and staff directories.
-- Existing full-list RPCs stay available for explicit export and picker flows.

create or replace function public.admin_customer_directory(
  p_search text default null,
  p_filter text default 'all',
  p_limit integer default 25,
  p_offset integer default 0
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_term text := nullif(btrim(left(coalesce(p_search, ''), 120)), '');
  v_digits text := regexp_replace(coalesce(p_search, ''), '[^0-9]', '', 'g');
  v_phone_term text;
  v_filter text := lower(btrim(coalesce(p_filter, 'all')));
  v_limit integer := greatest(1, least(coalesce(p_limit, 25), 100));
  v_offset integer := greatest(coalesce(p_offset, 0), 0);
  v_total integer;
  v_rows jsonb;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('customers.read') then
    raise exception 'missing permission: customers.read' using errcode = '42501';
  end if;
  if v_filter not in ('all', 'vip', 'blacklisted', 'buyers', 'noorders') then
    raise exception 'invalid customer filter' using errcode = '22023';
  end if;

  v_phone_term := case
    when left(v_digits, 5) = '00966' then substring(v_digits from 3)
    when left(v_digits, 3) = '966' then v_digits
    when left(v_digits, 2) = '05' and length(v_digits) = 10
      then '966' || substring(v_digits from 2)
    when left(v_digits, 1) = '5' and length(v_digits) = 9
      then '966' || v_digits
    else v_digits
  end;

  select count(*)::integer into v_total
    from identity.profiles p
   where not exists (
     select 1 from identity.staff_members sm where sm.user_id = p.id
   )
     and (v_filter <> 'vip' or p.is_vip)
     and (v_filter <> 'blacklisted' or p.is_blacklisted)
     and (v_filter <> 'buyers' or exists (
       select 1 from orders.orders o where o.user_id = p.id
     ))
     and (v_filter <> 'noorders' or not exists (
       select 1 from orders.orders o where o.user_id = p.id
     ))
     and (v_term is null
       or position(lower(v_term) in lower(coalesce(p.full_name, ''))) > 0
       or position(lower(v_term) in lower(coalesce(p.email, ''))) > 0
       or position(lower(v_term) in lower(coalesce(p.phone, ''))) > 0
       or (v_phone_term <> '' and (
         case
           when left(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 5) = '00966'
             then substring(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g') from 3)
           when left(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 3) = '966'
             then regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
           when left(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 2) = '05'
             and length(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')) = 10
             then '966' || substring(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g') from 2)
           when left(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 1) = '5'
             and length(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')) = 9
             then '966' || regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
           else regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
         end = v_phone_term
       ))
     );

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', page.id,
    'full_name', page.full_name,
    'email', page.email,
    'phone', page.phone,
    'avatar_url', page.avatar_url,
    'language', page.language,
    'last_seen_at', page.last_seen_at,
    'created_at', page.created_at,
    'updated_at', page.updated_at,
    'orders_count', page.orders_count,
    'total_spent', page.total_spent,
    'last_order_at', page.last_order_at,
    'is_vip', page.is_vip,
    'is_blacklisted', page.is_blacklisted,
    'admin_notes', page.admin_notes
  ) order by page.created_at desc nulls last, page.id desc), '[]'::jsonb)
    into v_rows
    from (
      select p.id, p.full_name, p.email, p.phone, p.avatar_url, p.language,
             p.last_seen_at, p.created_at, p.updated_at, p.is_vip,
             p.is_blacklisted, p.admin_notes,
             coalesce(o.cnt, 0) as orders_count,
             coalesce(o.spent, 0) as total_spent,
             o.last_order_at
        from identity.profiles p
        left join lateral (
          select count(*)::integer as cnt,
                 coalesce(sum(ord.grand_total), 0)::numeric as spent,
                 max(ord.placed_at) as last_order_at
            from orders.orders ord
           where ord.user_id = p.id
        ) o on true
       where not exists (
         select 1 from identity.staff_members sm where sm.user_id = p.id
       )
         and (v_filter <> 'vip' or p.is_vip)
         and (v_filter <> 'blacklisted' or p.is_blacklisted)
         and (v_filter <> 'buyers' or exists (
           select 1 from orders.orders ord where ord.user_id = p.id
         ))
         and (v_filter <> 'noorders' or not exists (
           select 1 from orders.orders ord where ord.user_id = p.id
         ))
         and (v_term is null
           or position(lower(v_term) in lower(coalesce(p.full_name, ''))) > 0
           or position(lower(v_term) in lower(coalesce(p.email, ''))) > 0
           or position(lower(v_term) in lower(coalesce(p.phone, ''))) > 0
           or (v_phone_term <> '' and (
             case
               when left(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 5) = '00966'
                 then substring(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g') from 3)
               when left(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 3) = '966'
                 then regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
               when left(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 2) = '05'
                 and length(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')) = 10
                 then '966' || substring(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g') from 2)
               when left(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 1) = '5'
                 and length(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')) = 9
                 then '966' || regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
               else regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
             end = v_phone_term
           ))
         )
       order by p.created_at desc nulls last, p.id desc
       limit v_limit offset v_offset
    ) page;

  return jsonb_build_object('rows', v_rows, 'total', v_total);
end;
$fn$;

revoke all on function public.admin_customer_directory(text, text, integer, integer)
  from public, anon;
grant execute on function public.admin_customer_directory(text, text, integer, integer)
  to authenticated;

create or replace function public.admin_staff_directory(
  p_search text default null,
  p_status text default 'all',
  p_role_codes text[] default '{}',
  p_permission_codes text[] default '{}',
  p_status_codes text[] default '{}',
  p_limit integer default 25,
  p_offset integer default 0
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_term text := nullif(btrim(left(coalesce(p_search, ''), 120)), '');
  v_status text := lower(btrim(coalesce(p_status, 'all')));
  v_role_codes text[] := coalesce(p_role_codes, '{}');
  v_permission_codes text[] := coalesce(p_permission_codes, '{}');
  v_status_codes text[] := coalesce(p_status_codes, '{}');
  v_limit integer := greatest(1, least(coalesce(p_limit, 25), 100));
  v_offset integer := greatest(coalesce(p_offset, 0), 0);
  v_total integer;
  v_rows jsonb;
  v_active integer;
  v_invited integer;
  v_suspended integer;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('admin.staff.read') then
    raise exception 'missing permission: admin.staff.read' using errcode = '42501';
  end if;
  if v_status not in ('all', 'active', 'invited', 'suspended') then
    raise exception 'invalid staff status filter' using errcode = '22023';
  end if;

  select count(*)::integer into v_total
    from identity.staff_members sm
   where (v_status = 'all' or sm.status = v_status)
     and (v_term is null
       or position(lower(v_term) in lower(coalesce(sm.full_name, ''))) > 0
       or position(lower(v_term) in lower(coalesce(sm.email, ''))) > 0
       or position(lower(v_term) in lower(coalesce(sm.status, ''))) > 0
       or sm.status = any(v_status_codes)
       or exists (
         select 1 from identity.staff_roles sr
         join identity.roles r on r.id = sr.role_id
         where sr.staff_id = sm.id
           and (position(lower(v_term) in lower(r.code)) > 0
             or position(lower(v_term) in lower(r.name_ar)) > 0
             or position(lower(v_term) in lower(r.name_en)) > 0
             or r.code = any(v_role_codes))
       )
       or exists (
         select 1 from identity.staff_roles sr
         join identity.role_permissions rp on rp.role_id = sr.role_id
         join identity.permissions p on p.id = rp.permission_id
         where sr.staff_id = sm.id
           and (position(lower(v_term) in lower(p.code)) > 0
             or p.code = any(v_permission_codes))
       )
     );

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', page.id,
    'user_id', page.user_id,
    'full_name', page.full_name,
    'email', page.email,
    'status', page.status,
    'avatar_url', page.avatar_url,
    'created_at', page.created_at,
    'accepted_at', page.accepted_at,
    'roles', page.roles,
    'permissions', page.permissions
  ) order by page.created_at, page.id), '[]'::jsonb)
    into v_rows
    from (
      select sm.id, sm.user_id, sm.full_name, sm.email, sm.status,
             sm.avatar_url, sm.created_at, sm.accepted_at,
             coalesce((
               select jsonb_agg(jsonb_build_object(
                 'role_id', sr.role_id,
                 'role_code', r.code,
                 'branch_id', sr.branch_id
               ) order by r.code)
                 from identity.staff_roles sr
                 join identity.roles r on r.id = sr.role_id
                where sr.staff_id = sm.id
             ), '[]'::jsonb) as roles,
             coalesce((
               select jsonb_agg(distinct p.code order by p.code)
                 from identity.staff_roles sr
                 join identity.role_permissions rp on rp.role_id = sr.role_id
                 join identity.permissions p on p.id = rp.permission_id
                where sr.staff_id = sm.id
             ), '[]'::jsonb) as permissions
        from identity.staff_members sm
       where (v_status = 'all' or sm.status = v_status)
         and (v_term is null
           or position(lower(v_term) in lower(coalesce(sm.full_name, ''))) > 0
           or position(lower(v_term) in lower(coalesce(sm.email, ''))) > 0
           or position(lower(v_term) in lower(coalesce(sm.status, ''))) > 0
           or sm.status = any(v_status_codes)
           or exists (
             select 1 from identity.staff_roles sr
             join identity.roles r on r.id = sr.role_id
             where sr.staff_id = sm.id
               and (position(lower(v_term) in lower(r.code)) > 0
               or position(lower(v_term) in lower(r.name_ar)) > 0
               or position(lower(v_term) in lower(r.name_en)) > 0
                 or r.code = any(v_role_codes))
           )
           or exists (
             select 1 from identity.staff_roles sr
             join identity.role_permissions rp on rp.role_id = sr.role_id
             join identity.permissions p on p.id = rp.permission_id
             where sr.staff_id = sm.id
               and (position(lower(v_term) in lower(p.code)) > 0
                 or p.code = any(v_permission_codes))
           )
         )
       order by sm.created_at, sm.id
       limit v_limit offset v_offset
    ) page;

  select count(*) filter (where sm.status = 'active')::integer,
         count(*) filter (where sm.status = 'invited')::integer,
         count(*) filter (where sm.status = 'suspended')::integer
    into v_active, v_invited, v_suspended
    from identity.staff_members sm;

  return jsonb_build_object(
    'rows', v_rows,
    'total', v_total,
    'metrics', jsonb_build_object(
      'active', coalesce(v_active, 0),
      'invited', coalesce(v_invited, 0),
      'suspended', coalesce(v_suspended, 0)
    )
  );
end;
$fn$;

revoke all on function public.admin_staff_directory(text, text, text[], text[], text[], integer, integer)
  from public, anon;
grant execute on function public.admin_staff_directory(text, text, text[], text[], text[], integer, integer)
  to authenticated;

notify pgrst, 'reload schema';
