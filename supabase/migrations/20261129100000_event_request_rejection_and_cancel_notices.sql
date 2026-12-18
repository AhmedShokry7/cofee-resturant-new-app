begin;

-- Preserve rejection explanations independently from offer notes while keeping
-- the existing quote_note field populated for older clients.
alter table floor.customer_event_requests
  add column if not exists rejection_reason text;

update floor.customer_event_requests
   set rejection_reason = quote_note
 where status = 'rejected'
   and rejection_reason is null
   and nullif(btrim(quote_note), '') is not null;

alter table floor.customer_event_requests
  drop constraint if exists ck_customer_event_rejection_reason;
alter table floor.customer_event_requests
  add constraint ck_customer_event_rejection_reason check (
    rejection_reason is null or char_length(rejection_reason) <= 1000
  );

create or replace function public.admin_reject_customer_event_request(
  p_id uuid, p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event floor.customer_event_requests%rowtype;
  v_staff uuid;
  v_reason text;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('tables.manage') then
    raise exception 'missing permission: tables.manage' using errcode = '42501';
  end if;

  select * into v_event
    from floor.customer_event_requests e
   where e.id = p_id
   for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if not identity.can_manage_branch(v_event.branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if v_event.status not in ('pending', 'quote_declined') then
    return jsonb_build_object('ok', false, 'reason', 'invalid_status');
  end if;

  v_reason := nullif(btrim(coalesce(p_note, '')), '');
  if v_reason is null or char_length(v_reason) > 1000 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_reason');
  end if;

  select s.id into v_staff
    from identity.staff_members s
   where s.user_id = auth.uid()
   limit 1;

  update floor.customer_event_requests
     set status = 'rejected',
         rejection_reason = v_reason,
         quote_note = v_reason,
         reviewed_by = coalesce(v_staff, reviewed_by),
         reviewed_at = now(),
         updated_at = now()
   where id = v_event.id;

  insert into engagement.notifications (
    user_id, type, title_ar, title_en, body_ar, body_en, payload,
    related_entity_type, related_entity_id, dedupe_key
  ) values (
    v_event.user_id,
    'system',
    'تم رفض طلب المناسبة',
    'Your event request was declined',
    'اعتذر الفرع عن طلب مناسبتك. السبب: ' || v_reason,
    'The branch could not accept your event request. Reason: ' || v_reason,
    jsonb_build_object(
      'destination', 'my_reservations',
      'event_request_id', v_event.id
    ),
    'event_request',
    v_event.id,
    'event_rejected:' || v_event.id::text || ':' || gen_random_uuid()::text
  );

  return jsonb_build_object('ok', true, 'reason', 'rejected');
end;
$$;
revoke all on function public.admin_reject_customer_event_request(uuid, text) from public, anon;
grant execute on function public.admin_reject_customer_event_request(uuid, text) to authenticated;

create or replace function public.admin_delete_customer_event_request(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event floor.customer_event_requests%rowtype;
  v_title_ar text;
  v_title_en text;
  v_body_ar text;
  v_body_en text;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('tables.manage') then
    raise exception 'missing permission: tables.manage' using errcode = '42501';
  end if;

  select * into v_event
    from floor.customer_event_requests e
   where e.id = p_id
   for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if not identity.can_manage_branch(v_event.branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;

  -- Rejected and customer-cancelled requests have already been communicated.
  if v_event.status not in ('rejected', 'cancelled') then
    if v_event.status = 'confirmed' then
      v_title_ar := 'تم تحديث طلب مناسبتك';
      v_title_en := 'Your event request was updated';
      v_body_ar := 'تم إغلاق طلب المناسبة من الفرع، وسيظل الحجز المؤكد المرتبط به محفوظًا.';
      v_body_en := 'The branch closed the event request. Its confirmed reservation remains in place.';
    else
      v_title_ar := 'تم إلغاء طلب المناسبة';
      v_title_en := 'Your event request was cancelled';
      v_body_ar := 'ألغى الفرع طلب مناسبتك. لو عندك استفسار، تواصل مع الفرع.';
      v_body_en := 'The branch cancelled your event request. If you have a question, contact the branch.';
    end if;

    insert into engagement.notifications (
      user_id, type, title_ar, title_en, body_ar, body_en, payload,
      related_entity_type, related_entity_id, dedupe_key
    ) values (
      v_event.user_id,
      'system',
      v_title_ar,
      v_title_en,
      v_body_ar,
      v_body_en,
      jsonb_build_object(
        'destination', 'my_reservations',
        'event_request_id', v_event.id
      ),
      'event_request',
      v_event.id,
      'event_cancelled:' || v_event.id::text || ':' || gen_random_uuid()::text
    );
  end if;

  -- Preserve the actual table reservation and only remove its link to this request.
  update floor.reservations
     set linked_event_id = null
   where linked_event_id = v_event.id;

  delete from floor.customer_event_requests where id = v_event.id;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.admin_delete_customer_event_request(uuid) from public, anon;
grant execute on function public.admin_delete_customer_event_request(uuid) to authenticated;

commit;
