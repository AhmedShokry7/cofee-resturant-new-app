-- Delivery operations reuse active identity.staff_members and their branch
-- grants. This adds eligibility and assignment history, not another identity.
begin;

insert into identity.permissions (code, name_ar, name_en, description)
values ('delivery.manage', 'إدارة التوصيل', 'Manage deliveries',
        'Manage branch delivery representatives, assignments and delivery progress.')
on conflict (code) do nothing;

insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
  from identity.roles r cross join identity.permissions p
 where r.code in ('manager','branch_manager')
   and p.code = 'delivery.manage'
on conflict do nothing;

create table if not exists orders.delivery_representatives (
  id uuid primary key default extensions.gen_random_uuid(),
  branch_id uuid not null references core.branches(id) on delete restrict,
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  active boolean not null default true,
  availability text not null default 'available'
    check (availability in ('available','busy','on_delivery','offline','on_break')),
  max_concurrent_deliveries integer not null default 3
    check (max_concurrent_deliveries between 1 and 50),
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (branch_id, staff_id)
);

create table if not exists orders.delivery_assignments (
  id uuid primary key default extensions.gen_random_uuid(),
  order_id uuid not null references orders.orders(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  is_current boolean not null default true,
  assignment_type text not null check (assignment_type in ('automatic','manual','reassignment')),
  status text not null default 'assigned'
    check (status in ('assigned','picked_up','out_for_delivery','delivered','failed',
      'customer_unavailable','customer_refused','invalid_address',
      'returning_to_branch','returned_to_branch','cancelled')),
  assigned_by uuid references identity.staff_members(id) on delete set null,
  reason text,
  assigned_at timestamptz not null default now(),
  picked_up_at timestamptz,
  delivered_at timestamptz,
  updated_at timestamptz not null default now()
);

-- Reconcile the pre-existing delivery table used by earlier deployments.
-- CREATE TABLE IF NOT EXISTS does not widen its legacy status constraint.
alter table orders.delivery_assignments
  drop constraint if exists delivery_assignments_status_check,
  add constraint delivery_assignments_status_check check (status in (
    'assigned','picked_up','out_for_delivery','delivered','failed',
    'customer_unavailable','customer_refused','invalid_address',
    'returning_to_branch','returned_to_branch','cancelled'
  ));

create table if not exists orders.delivery_branch_settings (
  branch_id uuid primary key references core.branches(id) on delete restrict,
  assignment_policy text not null default 'on_accept'
    check (assignment_policy in ('on_accept','on_preparation','on_ready','manual')),
  updated_at timestamptz not null default now(),
  updated_by uuid references identity.staff_members(id) on delete set null
);

-- Handover history records the channel/action outcome only. It deliberately
-- never stores rendered messages, addresses, or phone numbers.
create table if not exists orders.delivery_handovers (
  id uuid primary key default extensions.gen_random_uuid(),
  assignment_id uuid not null references orders.delivery_assignments(id) on delete restrict,
  order_id uuid not null references orders.orders(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  actor_id uuid references identity.staff_members(id) on delete set null,
  channel text not null check (channel in ('whatsapp','clipboard','native_share','phone','maps')),
  action text not null check (action in ('previewed','launch_attempted','launched','copied','shared','failed')),
  created_at timestamptz not null default now()
);

create table if not exists orders.delivery_events (
  id uuid primary key default extensions.gen_random_uuid(),
  assignment_id uuid not null references orders.delivery_assignments(id) on delete restrict,
  order_id uuid not null references orders.orders(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  actor_id uuid references identity.staff_members(id) on delete set null,
  event_type text not null check (event_type in
    ('assigned','reassigned','status_changed','order_cancelled','cash_collection_recorded')),
  from_status text,
  to_status text,
  reason text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists orders.delivery_cash_collections (
  id uuid primary key default extensions.gen_random_uuid(),
  assignment_id uuid not null unique references orders.delivery_assignments(id) on delete restrict,
  order_id uuid not null references orders.orders(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  representative_id uuid not null references identity.staff_members(id) on delete restrict,
  confirmed_by uuid not null references identity.staff_members(id) on delete restrict,
  payment_transaction_id uuid unique references payments.payment_transactions(id) on delete restrict,
  expected_amount numeric(12,2) not null check (expected_amount > 0),
  collected_amount numeric(12,2) not null check (collected_amount >= 0),
  collection_status text not null check (collection_status in ('collected','short','over')),
  discrepancy_reason text,
  confirmed_at timestamptz not null default now(),
  check ((collection_status='collected' and collected_amount=expected_amount)
      or (collection_status='short' and collected_amount<expected_amount
          and nullif(trim(discrepancy_reason),'') is not null)
      or (collection_status='over' and collected_amount>expected_amount
          and nullif(trim(discrepancy_reason),'') is not null))
);

create index if not exists ix_delivery_events_order_created
  on orders.delivery_events(order_id, created_at desc);

create unique index if not exists uq_delivery_assignment_current_order
  on orders.delivery_assignments(order_id) where is_current;
create index if not exists ix_delivery_assignment_branch_status
  on orders.delivery_assignments(branch_id, status, assigned_at desc);
create index if not exists ix_delivery_representative_branch_active
  on orders.delivery_representatives(branch_id, active, availability);

alter table orders.delivery_representatives enable row level security;
alter table orders.delivery_assignments enable row level security;
alter table orders.delivery_branch_settings enable row level security;
alter table orders.delivery_handovers enable row level security;
alter table orders.delivery_events enable row level security;
alter table orders.delivery_cash_collections enable row level security;
revoke all on orders.delivery_representatives, orders.delivery_assignments,
  orders.delivery_branch_settings, orders.delivery_handovers,
  orders.delivery_events, orders.delivery_cash_collections
  from public, anon, authenticated;
grant select, insert, update, delete on orders.delivery_representatives,
  orders.delivery_assignments, orders.delivery_branch_settings to service_role;

create or replace function orders.try_auto_assign_delivery(p_order_id uuid)
returns void language plpgsql security definer set search_path = '' as $fn$
declare
  v_order orders.orders%rowtype;
  v_rep orders.delivery_representatives%rowtype;
  v_count integer;
  v_workload integer;
  v_assignment_id uuid;
begin
  select * into v_order from orders.orders where id = p_order_id for update;
  if not found or v_order.fulfillment_type <> 'delivery'
     or v_order.status not in ('confirmed','preparing','ready') then return; end if;
  if exists (select 1 from orders.delivery_assignments
              where order_id = p_order_id and is_current) then return; end if;

  select count(*) into v_count
    from orders.delivery_representatives dr
    join identity.staff_members sm on sm.id = dr.staff_id and sm.status = 'active'
   where dr.branch_id = v_order.branch_id and dr.active
     and dr.availability = 'available'
     and exists (select 1 from identity.staff_roles sr
                  where sr.staff_id = dr.staff_id
                    and (sr.branch_id is null or sr.branch_id = v_order.branch_id))
     and (select count(*) from orders.delivery_assignments da
           where da.staff_id=dr.staff_id and da.branch_id=dr.branch_id
             and da.is_current and da.status in ('assigned','picked_up','out_for_delivery'))
         < dr.max_concurrent_deliveries;
  if v_count <> 1 then return; end if;

  select dr.* into v_rep
    from orders.delivery_representatives dr
    join identity.staff_members sm on sm.id = dr.staff_id and sm.status = 'active'
   where dr.branch_id = v_order.branch_id and dr.active
     and dr.availability = 'available'
     and exists (select 1 from identity.staff_roles sr
                  where sr.staff_id = dr.staff_id
                    and (sr.branch_id is null or sr.branch_id = v_order.branch_id))
     and (select count(*) from orders.delivery_assignments da
           where da.staff_id=dr.staff_id and da.branch_id=dr.branch_id
             and da.is_current and da.status in ('assigned','picked_up','out_for_delivery'))
         < dr.max_concurrent_deliveries
   for update of dr;
  if not found then return; end if;
  select count(*) into v_workload from orders.delivery_assignments da
   where da.staff_id=v_rep.staff_id and da.branch_id=v_rep.branch_id and da.is_current
     and da.status in ('assigned','picked_up','out_for_delivery');
  if v_workload >= v_rep.max_concurrent_deliveries then return; end if;

  insert into orders.delivery_assignments(order_id, branch_id, staff_id, assignment_type)
  values (p_order_id, v_order.branch_id, v_rep.staff_id, 'automatic')
  returning id into v_assignment_id;
  insert into orders.delivery_events(assignment_id,order_id,branch_id,event_type,to_status,metadata)
  values(v_assignment_id,p_order_id,v_order.branch_id,'assigned','assigned',
    jsonb_build_object('staff_id',v_rep.staff_id,'assignment_type','automatic'));
  insert into orders.order_events(order_id, event_type, payload)
  values (p_order_id, 'delivery_assignment_auto', jsonb_build_object(
    'staff_id', v_rep.staff_id, 'branch_id', v_order.branch_id));
end;
$fn$;
revoke all on function orders.try_auto_assign_delivery(uuid) from public, anon, authenticated;

create or replace function orders.on_delivery_order_accepted()
returns trigger language plpgsql security definer set search_path = '' as $fn$
declare v_policy text;
  v_assignment orders.delivery_assignments%rowtype;
begin
  if new.status = 'cancelled' and old.status is distinct from new.status then
    for v_assignment in select * from orders.delivery_assignments
      where order_id=new.id and is_current
        and status in ('assigned','picked_up','out_for_delivery',
          'failed','customer_unavailable','customer_refused','invalid_address',
          'returning_to_branch','returned_to_branch')
      for update
    loop
      update orders.delivery_assignments set status='cancelled',updated_at=now()
       where id=v_assignment.id;
      insert into orders.delivery_events(assignment_id,order_id,branch_id,event_type,
        from_status,to_status,reason,metadata)
      values(v_assignment.id,new.id,v_assignment.branch_id,'order_cancelled',
        v_assignment.status,'cancelled',new.cancel_reason,jsonb_build_object('order_status','cancelled'));
    end loop;
  end if;
  select coalesce((select s.assignment_policy from orders.delivery_branch_settings s
    where s.branch_id=new.branch_id),'on_accept') into v_policy;
  if new.status is distinct from old.status and new.fulfillment_type = 'delivery'
     and ((v_policy='on_accept' and new.status='confirmed')
       or (v_policy='on_preparation' and new.status='preparing')
       or (v_policy='on_ready' and new.status='ready')) then
    perform orders.try_auto_assign_delivery(new.id);
  end if;
  return new;
end;
$fn$;
drop trigger if exists tr_delivery_auto_assignment on orders.orders;
create trigger tr_delivery_auto_assignment after update of status on orders.orders
  for each row execute function orders.on_delivery_order_accepted();
revoke all on function orders.on_delivery_order_accepted() from public, anon, authenticated;

create or replace function public.admin_delivery_center()
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage') then
    raise exception 'missing permission: delivery.manage' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'orders', coalesce((select jsonb_agg(jsonb_build_object(
      'id', o.id, 'order_number', o.order_number, 'branch_id', o.branch_id,
      'branch_name_ar', b.name_ar, 'branch_name_en', b.name_en,
      'status', o.status, 'payment_status', o.payment_status,
      'payment_method_id', o.payment_method_id,
      'payment_method_code', pm.code,
      'payment_method_ar', pm.name_ar, 'payment_method_en', pm.name_en,
      'grand_total', o.grand_total,
      'cash_due', case when pm.code='cash' and o.payment_status in ('unpaid','pending')
                       then greatest(o.grand_total - coalesce((select sum(t.amount)
                         from payments.payment_transactions t where t.order_id=o.id
                           and t.status='captured' and t.verified_by_server),0),0)
                       else 0 end,
      'verified_paid', coalesce((select sum(t.amount) from payments.payment_transactions t
        where t.order_id=o.id and t.status='captured' and t.verified_by_server),0),
      'verified_refunded', coalesce((select sum(r.confirmed_amount) from payments.payment_refunds r
        where r.order_id=o.id and r.status='succeeded'),0),
      'customer_note', o.customer_note,
      'placed_at', o.placed_at, 'address', o.delivery_address_snapshot,
      'customer_name', p.full_name, 'customer_phone', p.phone,
      'assignment_id', da.id, 'representative_id', da.staff_id,
      'representative_name', sm.full_name, 'delivery_status', da.status,
      'representative_phone', er.phone,
      'branch_address', b.address, 'branch_phone', b.phone,
      'representative_availability', dr.availability,
      'representative_active', dr.active,
      'representative_capacity', dr.max_concurrent_deliveries,
      'representative_workload', (select count(*) from orders.delivery_assignments cur
        where cur.staff_id=da.staff_id and cur.branch_id=da.branch_id and cur.is_current
          and cur.status in ('assigned','picked_up','out_for_delivery')),
      'assignment_type', da.assignment_type,
      'picked_up_at', da.picked_up_at,
      'delivered_at', da.delivered_at,
      'handover_history', coalesce((select jsonb_agg(jsonb_build_object(
        'channel',h.channel,'action',h.action,'created_at',h.created_at)
        order by h.created_at desc) from orders.delivery_handovers h
        where h.assignment_id=da.id),'[]'::jsonb),
      'delivery_events', coalesce((select jsonb_agg(jsonb_build_object(
        'event_type',e.event_type,'from_status',e.from_status,'to_status',e.to_status,
        'reason',e.reason,'created_at',e.created_at,
        'actor_name',actor.full_name,'metadata',e.metadata)
        order by e.created_at desc) from orders.delivery_events e
        left join identity.staff_members actor on actor.id=e.actor_id
        where e.order_id=o.id),'[]'::jsonb),
      'cash_collection', (select jsonb_build_object(
        'expected_amount',cc.expected_amount,'collected_amount',cc.collected_amount,
        'status',cc.collection_status,'discrepancy_reason',cc.discrepancy_reason,
        'confirmed_at',cc.confirmed_at,'representative_name',rep.full_name,
        'confirmed_by_name',confirmer.full_name)
        from orders.delivery_cash_collections cc
        join identity.staff_members rep on rep.id=cc.representative_id
        join identity.staff_members confirmer on confirmer.id=cc.confirmed_by
        where cc.assignment_id=da.id),
      'prior_assignments', coalesce((select jsonb_agg(jsonb_build_object(
        'representative_name', prior_sm.full_name,
        'assigned_at', prior.assigned_at,
        'assignment_type', prior.assignment_type,
        'reason', prior.reason) order by prior.assigned_at desc)
        from orders.delivery_assignments prior
        join identity.staff_members prior_sm on prior_sm.id=prior.staff_id
       where prior.order_id=o.id and not prior.is_current), '[]'::jsonb)
    ) order by o.placed_at desc)
      from orders.orders o join core.branches b on b.id=o.branch_id
      left join identity.profiles p on p.id=o.user_id
      left join payments.payment_methods pm on pm.id=o.payment_method_id
      left join orders.delivery_assignments da on da.order_id=o.id and da.is_current
      left join identity.staff_members sm on sm.id=da.staff_id
      left join orders.delivery_representatives dr on dr.staff_id=da.staff_id and dr.branch_id=da.branch_id
      left join hr.employment_records er on er.staff_id=da.staff_id
     where o.fulfillment_type='delivery'
       and identity.can_manage_branch(o.branch_id)), '[]'::jsonb),
    'representatives', coalesce((select jsonb_agg(jsonb_build_object(
      'id', dr.id, 'staff_id', dr.staff_id, 'branch_id', dr.branch_id,
      'branch_name_ar', b.name_ar, 'branch_name_en', b.name_en,
      'full_name', sm.full_name, 'email', sm.email, 'phone', er.phone, 'active', dr.active,
      'availability', dr.availability, 'capacity', dr.max_concurrent_deliveries,
      'notes', dr.notes, 'workload', (select count(*) from orders.delivery_assignments da
        where da.staff_id=dr.staff_id and da.branch_id=dr.branch_id and da.is_current
          and da.status in ('assigned','picked_up','out_for_delivery'))
    ) order by b.name_en, sm.full_name)
      from orders.delivery_representatives dr
      join core.branches b on b.id=dr.branch_id
      join identity.staff_members sm on sm.id=dr.staff_id
      left join hr.employment_records er on er.staff_id=dr.staff_id
     where identity.can_manage_branch(dr.branch_id)), '[]'::jsonb)
    , 'settings', coalesce((select jsonb_agg(jsonb_build_object(
      'branch_id',b.id,'branch_name_ar',b.name_ar,'branch_name_en',b.name_en,
      'assignment_policy',coalesce(s.assignment_policy,'on_accept')) order by b.name_en)
      from core.branches b left join orders.delivery_branch_settings s on s.branch_id=b.id
     where identity.can_manage_branch(b.id)), '[]'::jsonb)
  ) into v;
  return v;
end;
$fn$;
revoke all on function public.admin_delivery_center() from public, anon;
grant execute on function public.admin_delivery_center() to authenticated;

create or replace function public.admin_delivery_staff_candidates()
returns jsonb language plpgsql security definer set search_path = '' as $fn$
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage') then
    raise exception 'missing permission: delivery.manage' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'staff_id',sm.id,'full_name',sm.full_name,'email',sm.email,
      'phone',er.phone,
      'branch_id',b.id,'branch_name_ar',b.name_ar,'branch_name_en',b.name_en,
      'is_representative',exists(select 1 from orders.delivery_representatives dr
        where dr.staff_id=sm.id and dr.branch_id=b.id))
    order by b.name_en,sm.full_name)
    from identity.staff_members sm
    join identity.staff_roles sr on sr.staff_id=sm.id
    join core.branches b on (sr.branch_id is null or sr.branch_id=b.id)
    left join hr.employment_records er on er.staff_id=sm.id
   where sm.status='active' and identity.can_manage_branch(b.id)), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_delivery_staff_candidates() from public, anon;
grant execute on function public.admin_delivery_staff_candidates() to authenticated;

create or replace function public.admin_delivery_record_handover(
  p_order_id uuid, p_channel text, p_action text
) returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_order orders.orders%rowtype; v_assignment orders.delivery_assignments%rowtype;
  v_actor uuid;
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage') then
    raise exception 'missing permission: delivery.manage' using errcode='42501'; end if;
  if p_channel not in ('whatsapp','clipboard','native_share','phone','maps')
     or p_action not in ('previewed','launch_attempted','launched','copied','shared','failed') then
    raise exception 'invalid handover action' using errcode='22023'; end if;
  select * into v_order from orders.orders where id=p_order_id and fulfillment_type='delivery';
  if not found then raise exception 'delivery order not found' using errcode='P0002'; end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'delivery branch access denied' using errcode='42501'; end if;
  select * into v_assignment from orders.delivery_assignments
   where order_id=p_order_id and is_current;
  if not found then raise exception 'delivery is unassigned' using errcode='22023'; end if;
  select id into v_actor from identity.staff_members where user_id=auth.uid() and status='active';
  insert into orders.delivery_handovers(assignment_id,order_id,branch_id,actor_id,channel,action)
  values(v_assignment.id,p_order_id,v_order.branch_id,v_actor,p_channel,p_action);
  return jsonb_build_object('ok',true);
end;
$fn$;
revoke all on function public.admin_delivery_record_handover(uuid,text,text) from public,anon;
grant execute on function public.admin_delivery_record_handover(uuid,text,text) to authenticated;

create or replace function public.admin_delivery_save_policy(p_branch_id uuid,p_policy text)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid;
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage')
     or not identity.can_manage_branch(p_branch_id) then
    raise exception 'delivery branch access denied' using errcode='42501'; end if;
  if p_policy not in ('on_accept','on_preparation','on_ready','manual') then
    raise exception 'invalid delivery assignment policy' using errcode='22023'; end if;
  select id into v_actor from identity.staff_members where user_id=auth.uid() and status='active';
  insert into orders.delivery_branch_settings(branch_id,assignment_policy,updated_by)
  values(p_branch_id,p_policy,v_actor)
  on conflict(branch_id) do update set assignment_policy=excluded.assignment_policy,
    updated_by=excluded.updated_by,updated_at=now();
  return jsonb_build_object('ok',true);
end;
$fn$;
revoke all on function public.admin_delivery_save_policy(uuid,text) from public, anon;
grant execute on function public.admin_delivery_save_policy(uuid,text) to authenticated;

create or replace function public.admin_delivery_save_representative(
  p_branch_id uuid, p_staff_id uuid, p_active boolean, p_availability text,
  p_capacity integer, p_notes text
) returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_id uuid;
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage')
     or not identity.can_manage_branch(p_branch_id) then
    raise exception 'delivery branch access denied' using errcode = '42501';
  end if;
  if p_availability not in ('available','busy','on_delivery','offline','on_break')
     or p_capacity not between 1 and 50 or length(coalesce(p_notes,'')) > 1000 then
    raise exception 'invalid representative settings' using errcode = '22023';
  end if;
  if not exists (select 1 from identity.staff_members sm
      where sm.id=p_staff_id and sm.status='active') then
    raise exception 'representative must be active staff' using errcode = '22023';
  end if;
  if not exists (select 1 from identity.staff_roles sr
      where sr.staff_id=p_staff_id and (sr.branch_id is null or sr.branch_id=p_branch_id)) then
    raise exception 'representative is not authorized for branch' using errcode = '42501';
  end if;
  insert into orders.delivery_representatives(branch_id,staff_id,active,availability,max_concurrent_deliveries,notes)
  values(p_branch_id,p_staff_id,p_active,p_availability,p_capacity,coalesce(p_notes,''))
  on conflict(branch_id,staff_id) do update set active=excluded.active,
    availability=excluded.availability, max_concurrent_deliveries=excluded.max_concurrent_deliveries,
    notes=excluded.notes, updated_at=now()
  returning id into v_id;
  return jsonb_build_object('ok',true,'id',v_id);
end;
$fn$;
revoke all on function public.admin_delivery_save_representative(uuid,uuid,boolean,text,integer,text) from public, anon;
grant execute on function public.admin_delivery_save_representative(uuid,uuid,boolean,text,integer,text) to authenticated;

create or replace function public.admin_delivery_assign_order(
  p_order_id uuid, p_staff_id uuid, p_reason text default null
) returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_order orders.orders%rowtype; v_rep orders.delivery_representatives%rowtype;
  v_old orders.delivery_assignments%rowtype; v_workload integer; v_actor uuid;
  v_new_assignment_id uuid; v_has_old boolean := false;
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage') then
    raise exception 'missing permission: delivery.manage' using errcode = '42501';
  end if;
  select id into v_actor from identity.staff_members where user_id=auth.uid() and status='active';
  select * into v_order from orders.orders where id=p_order_id and fulfillment_type='delivery' for update;
  if not found then raise exception 'delivery order not found' using errcode='P0002'; end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'delivery branch access denied' using errcode='42501'; end if;
  if v_order.status in ('completed','cancelled') then
    raise exception 'closed delivery cannot be assigned' using errcode='22023'; end if;
  select * into v_old from orders.delivery_assignments
   where order_id=p_order_id and is_current for update;
  v_has_old := found;
  if found and v_old.staff_id=p_staff_id then return jsonb_build_object('ok',true,'unchanged',true); end if;
  if found and nullif(trim(coalesce(p_reason,'')),'') is null then
    raise exception 'reassignment reason required' using errcode='22023'; end if;

  select * into v_rep from orders.delivery_representatives
   where branch_id=v_order.branch_id and staff_id=p_staff_id and active
     and availability='available' for update;
  if not found or not exists(select 1 from identity.staff_members sm
      where sm.id=p_staff_id and sm.status='active')
     or not exists(select 1 from identity.staff_roles sr where sr.staff_id=p_staff_id
      and (sr.branch_id is null or sr.branch_id=v_order.branch_id)) then
    raise exception 'representative is not eligible for branch' using errcode='22023';
  end if;
  select count(*) into v_workload from orders.delivery_assignments da
   where da.staff_id=p_staff_id and da.branch_id=v_order.branch_id and da.is_current
     and da.status in ('assigned','picked_up','out_for_delivery') and da.order_id<>p_order_id;
  if v_workload >= v_rep.max_concurrent_deliveries then
    raise exception 'representative capacity reached' using errcode='22023'; end if;
  if v_has_old then update orders.delivery_assignments set is_current=false,updated_at=now() where id=v_old.id; end if;
  insert into orders.delivery_assignments(order_id,branch_id,staff_id,assignment_type,assigned_by,reason)
  values(p_order_id,v_order.branch_id,p_staff_id,
    case when v_has_old then 'reassignment' else 'manual' end,v_actor,p_reason)
  returning id into v_new_assignment_id;
  insert into orders.delivery_events(assignment_id,order_id,branch_id,actor_id,event_type,
    from_status,to_status,reason,metadata)
  values(v_new_assignment_id,p_order_id,v_order.branch_id,v_actor,
    case when v_has_old then 'reassigned' else 'assigned' end,
    case when v_has_old then v_old.status else null end,'assigned',p_reason,
    jsonb_build_object('staff_id',p_staff_id,'previous_staff_id',v_old.staff_id));
  insert into orders.order_events(order_id,event_type,payload)
  values(p_order_id,case when v_has_old then 'delivery_reassigned' else 'delivery_assignment_manual' end,
    jsonb_build_object('staff_id',p_staff_id,'previous_staff_id',v_old.staff_id,'reason',p_reason));
  return jsonb_build_object('ok',true);
end;
$fn$;
revoke all on function public.admin_delivery_assign_order(uuid,uuid,text) from public, anon;
grant execute on function public.admin_delivery_assign_order(uuid,uuid,text) to authenticated;

create or replace function public.admin_delivery_set_status(
  p_order_id uuid,p_status text,p_reason text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_da orders.delivery_assignments%rowtype; v_order orders.orders%rowtype;
  v_from text; v_next_order_status text; v_actor uuid;
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage') then
    raise exception 'missing permission: delivery.manage' using errcode='42501'; end if;
  select * into v_order from orders.orders where id=p_order_id for update;
  if not found or v_order.fulfillment_type <> 'delivery' then
    raise exception 'delivery order not found' using errcode='P0002'; end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'delivery branch access denied' using errcode='42501'; end if;
  select * into v_da from orders.delivery_assignments where order_id=p_order_id and is_current for update;
  if not found then raise exception 'delivery is unassigned' using errcode='22023'; end if;
  select id into v_actor from identity.staff_members where user_id=auth.uid() and status='active';
  v_from := v_da.status;
  if p_status not in ('picked_up','out_for_delivery','delivered','failed',
      'customer_unavailable','customer_refused','invalid_address',
      'returning_to_branch','returned_to_branch')
     or (v_from='assigned' and p_status <> 'picked_up')
     or (v_from='picked_up' and p_status not in ('out_for_delivery','failed',
       'customer_unavailable','customer_refused','invalid_address'))
     or (v_from='out_for_delivery' and p_status not in ('delivered','failed',
       'customer_unavailable','customer_refused','invalid_address'))
     or (v_from in ('failed','customer_unavailable','customer_refused','invalid_address')
       and p_status <> 'returning_to_branch')
     or (v_from='returning_to_branch' and p_status <> 'returned_to_branch') then
    raise exception 'invalid delivery status transition' using errcode='22023'; end if;
  if p_status in ('failed','customer_unavailable','customer_refused','invalid_address','returning_to_branch')
     and nullif(trim(coalesce(p_reason,'')),'') is null then
    raise exception 'delivery reason required' using errcode='22023'; end if;
  update orders.delivery_assignments set status=p_status, updated_at=now(),
    picked_up_at=case when p_status='picked_up' then now() else picked_up_at end,
    delivered_at=case when p_status='delivered' then now() else delivered_at end
   where id=v_da.id;
  if p_status='out_for_delivery' then v_next_order_status := 'out_for_delivery';
  elsif p_status='delivered' then v_next_order_status := 'completed'; end if;
  if v_next_order_status is not null and v_order.status is distinct from v_next_order_status then
    if not exists(select 1 from orders.status_transitions st
      where st.from_status=v_order.status and st.to_status=v_next_order_status and st.is_allowed) then
      raise exception 'order lifecycle does not allow delivery transition' using errcode='22023'; end if;
    update orders.orders set status=v_next_order_status,
      completed_at=case when v_next_order_status='completed' then now() else completed_at end
     where id=p_order_id;
    insert into orders.order_status_history(order_id,from_status,to_status,changed_by,note)
    values(p_order_id,v_order.status,v_next_order_status,auth.uid(),'delivery handoff');
  end if;
  insert into orders.delivery_events(assignment_id,order_id,branch_id,actor_id,event_type,
    from_status,to_status,reason)
  values(v_da.id,p_order_id,v_order.branch_id,v_actor,'status_changed',v_from,p_status,p_reason);
  insert into orders.order_events(order_id,event_type,payload)
  values(p_order_id,'delivery_status_changed',jsonb_build_object(
    'from',v_from,'to',p_status,'reason',p_reason,'assignment_id',v_da.id));
  return jsonb_build_object('ok',true);
end;
$fn$;
-- The earlier two-argument RPC can otherwise remain callable after this
-- overload is installed and bypass the new reason and lifecycle contract.
do $block$
begin
  if to_regprocedure('public.admin_delivery_set_status(uuid,text)') is not null then
    execute 'revoke all on function public.admin_delivery_set_status(uuid,text) from public, anon, authenticated';
  end if;
end;
$block$;
revoke all on function public.admin_delivery_set_status(uuid,text,text) from public, anon;
grant execute on function public.admin_delivery_set_status(uuid,text,text) to authenticated;

create or replace function public.admin_delivery_confirm_cash_collection(
  p_order_id uuid,p_collected_amount numeric,p_discrepancy_reason text default null
) returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_order orders.orders%rowtype; v_assignment orders.delivery_assignments%rowtype;
  v_actor uuid; v_cash_method uuid; v_expected numeric(12,2); v_status text;
  v_existing orders.delivery_cash_collections%rowtype; v_collection_id uuid; v_tx_id uuid;
begin
  if not identity.is_staff() then
    raise exception 'staff authentication required' using errcode='42501'; end if;
  select id into v_actor from identity.staff_members where user_id=auth.uid() and status='active';
  if v_actor is null then raise exception 'active staff identity required' using errcode='42501'; end if;
  select * into v_order from orders.orders
   where id=p_order_id and fulfillment_type='delivery' for update;
  if not found then raise exception 'delivery order not found' using errcode='P0002'; end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'delivery branch access denied' using errcode='42501'; end if;
  select * into v_assignment from orders.delivery_assignments
   where order_id=p_order_id and is_current for update;
  if not found then raise exception 'delivery is unassigned' using errcode='22023'; end if;
  if v_actor <> v_assignment.staff_id
     and (not identity.has_permission('delivery.manage')
       or not identity.can_manage_branch(v_order.branch_id)) then
    raise exception 'only the assigned representative or an authorized branch manager may confirm collection'
      using errcode='42501'; end if;
  select pm.id into v_cash_method from payments.payment_methods pm
   where pm.id=v_order.payment_method_id and pm.code='cash';
  if v_cash_method is null then raise exception 'cash collection is not applicable' using errcode='22023'; end if;
  if v_assignment.status <> 'delivered' then
    raise exception 'delivery must be marked delivered before cash confirmation' using errcode='22023'; end if;
  if p_collected_amount is null or p_collected_amount < 0
     or p_collected_amount > 9999999999.99 then
    raise exception 'invalid collected amount' using errcode='22023'; end if;
  select * into v_existing from orders.delivery_cash_collections
   where assignment_id=v_assignment.id for update;
  if found then
    if v_existing.collected_amount=p_collected_amount
       and coalesce(v_existing.discrepancy_reason,'')=coalesce(nullif(trim(p_discrepancy_reason),''),'') then
      return jsonb_build_object('ok',true,'duplicate',true,
        'collection_id',v_existing.id,'status',v_existing.collection_status);
    end if;
    raise exception 'cash collection was already confirmed' using errcode='23505';
  end if;
  if v_order.payment_status not in ('unpaid','pending') then
    raise exception 'order is not awaiting cash payment' using errcode='22023'; end if;
  select greatest(v_order.grand_total - coalesce(sum(t.amount),0),0)::numeric(12,2)
    into v_expected from payments.payment_transactions t
   where t.order_id=p_order_id and t.status='captured' and t.verified_by_server;
  if v_expected <= 0 then raise exception 'no cash remains due' using errcode='22023'; end if;
  if p_collected_amount < v_expected then v_status := 'short';
  elsif p_collected_amount > v_expected then v_status := 'over';
  else v_status := 'collected'; end if;
  if v_status <> 'collected' and nullif(trim(coalesce(p_discrepancy_reason,'')),'') is null then
    raise exception 'discrepancy reason required' using errcode='22023'; end if;
  insert into orders.delivery_cash_collections(assignment_id,order_id,branch_id,
    representative_id,confirmed_by,expected_amount,collected_amount,collection_status,discrepancy_reason)
  values(v_assignment.id,p_order_id,v_order.branch_id,v_assignment.staff_id,v_actor,
    v_expected,p_collected_amount,v_status,nullif(trim(p_discrepancy_reason),''))
  returning id into v_collection_id;
  if v_status='collected' then
    insert into payments.payment_transactions(order_id,method_id,provider,provider_reference,
      amount,currency_code,status,paid_at,verified_by_server)
    values(p_order_id,v_cash_method,'delivery_cash','delivery:'||v_assignment.id::text,
      p_collected_amount,v_order.currency_code,'captured',now(),true)
    returning id into v_tx_id;
    update orders.delivery_cash_collections set payment_transaction_id=v_tx_id where id=v_collection_id;
    update orders.orders set payment_status='paid' where id=p_order_id;
  end if;
  insert into orders.delivery_events(assignment_id,order_id,branch_id,actor_id,event_type,
    reason,metadata)
  values(v_assignment.id,p_order_id,v_order.branch_id,v_actor,'cash_collection_recorded',
    nullif(trim(p_discrepancy_reason),''),jsonb_build_object(
      'collection_id',v_collection_id,'expected_amount',v_expected,
      'collected_amount',p_collected_amount,'status',v_status,
      'representative_id',v_assignment.staff_id,'payment_transaction_id',v_tx_id));
  return jsonb_build_object('ok',true,'collection_id',v_collection_id,
    'status',v_status,'expected_amount',v_expected,'collected_amount',p_collected_amount);
end;
$fn$;
revoke all on function public.admin_delivery_confirm_cash_collection(uuid,numeric,text) from public,anon;
grant execute on function public.admin_delivery_confirm_cash_collection(uuid,numeric,text) to authenticated;

commit;
