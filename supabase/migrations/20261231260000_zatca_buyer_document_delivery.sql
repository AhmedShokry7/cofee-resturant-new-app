begin;

-- Append-only audit of buyer and staff access to private fiscal archives.
-- This records authorization/link issuance, not proof that a device printed
-- the file or that a recipient opened a mock delivery.
create table orders.invoice_document_delivery_events (
  id uuid primary key default extensions.gen_random_uuid(),
  invoice_id uuid references orders.invoices(id) on delete restrict,
  adjustment_id uuid references orders.invoice_adjustments(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  actor_id uuid not null,
  intent text not null check (intent in
    ('view', 'download', 'share', 'print', 'mock_send')),
  artifact text not null check (artifact in ('pdfa3', 'xml', 'pdfa3_xml')),
  outcome text not null check (outcome in ('authorized', 'mocked')),
  provider text not null check (provider in ('private_storage', 'mock')),
  request_id uuid not null,
  expires_at timestamptz,
  recipient_sha256 text check (
    recipient_sha256 is null or recipient_sha256 ~ '^[0-9a-f]{64}$'
  ),
  retry_of uuid references orders.invoice_document_delivery_events(id)
    on delete restrict,
  created_at timestamptz not null default clock_timestamp(),
  constraint invoice_document_delivery_one_document check
    (num_nonnulls(invoice_id, adjustment_id) = 1),
  constraint invoice_document_delivery_provider_check check (
    (intent = 'mock_send' and outcome = 'mocked' and provider = 'mock'
      and recipient_sha256 is not null and expires_at is null)
    or
    (intent <> 'mock_send' and outcome = 'authorized'
      and provider = 'private_storage' and recipient_sha256 is null
      and expires_at is not null)
  )
);

create unique index invoice_document_delivery_request_uq
  on orders.invoice_document_delivery_events
    (actor_id, coalesce(invoice_id, adjustment_id), request_id);
create index invoice_document_delivery_history_idx
  on orders.invoice_document_delivery_events
    (invoice_id, created_at desc) where invoice_id is not null;
create index invoice_adjustment_delivery_history_idx
  on orders.invoice_document_delivery_events
    (adjustment_id, created_at desc) where adjustment_id is not null;

alter table orders.invoice_document_delivery_events enable row level security;
revoke all on orders.invoice_document_delivery_events
  from public, anon, authenticated, service_role;

create function orders.reject_invoice_document_delivery_mutation()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  raise exception 'invoice document delivery history is immutable'
    using errcode = '55000';
end;
$fn$;
revoke all on function orders.reject_invoice_document_delivery_mutation()
  from public, anon, authenticated, service_role;
create trigger invoice_document_delivery_immutable
  before update or delete on orders.invoice_document_delivery_events
  for each row execute function orders.reject_invoice_document_delivery_mutation();

create function public.record_invoice_document_delivery(
  p_invoice_id uuid,
  p_adjustment_id uuid,
  p_intent text,
  p_artifact text,
  p_request_id uuid,
  p_expires_at timestamptz default null,
  p_recipient text default null,
  p_retry_of uuid default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_context jsonb;
  v_branch uuid;
  v_recipient text;
  v_recipient_hash text;
  v_event orders.invoice_document_delivery_events%rowtype;
  v_duplicate boolean := false;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if num_nonnulls(p_invoice_id, p_adjustment_id) <> 1
     or p_request_id is null
     or p_intent is null
     or p_artifact is null
     or p_intent not in ('view', 'download', 'share', 'print', 'mock_send')
     or p_artifact not in ('pdfa3', 'xml', 'pdfa3_xml') then
    raise exception 'invalid invoice delivery request' using errcode = '22023';
  end if;

  if p_invoice_id is not null then
    v_context := public.invoice_document_access(p_invoice_id);
    select i.branch_id into strict v_branch
      from orders.invoices i where i.id = p_invoice_id;
  else
    v_context := public.invoice_adjustment_document_access(p_adjustment_id);
    select i.branch_id into strict v_branch
      from orders.invoice_adjustments a
      join orders.invoices i on i.id = a.invoice_id
     where a.id = p_adjustment_id;
  end if;

  if p_artifact in ('xml', 'pdfa3_xml')
     and nullif(v_context->>'phase2_xml', '') is null then
    raise exception 'invoice xml is not available' using errcode = '55000';
  end if;

  if p_intent = 'mock_send' then
    v_recipient := lower(btrim(coalesce(p_recipient, '')));
    if length(v_recipient) > 254
       or v_recipient !~ '^[a-z0-9.!#$%&''*+/=?^_`{|}~-]+@[a-z0-9.-]+\.test$'
       or p_expires_at is not null then
      raise exception 'synthetic_recipient_required' using errcode = '22023';
    end if;
    v_recipient_hash := encode(
      extensions.digest(convert_to(v_recipient, 'UTF8'), 'sha256'), 'hex'
    );
  elsif p_recipient is not null
     or p_expires_at is null
     or p_expires_at <= clock_timestamp()
     or p_expires_at > clock_timestamp() + interval '10 minutes' then
    raise exception 'invalid_document_access_expiration' using errcode = '22023';
  end if;

  if p_retry_of is not null and not exists (
    select 1 from orders.invoice_document_delivery_events e
     where e.id = p_retry_of
       and e.actor_id = auth.uid()
       and e.intent = 'mock_send'
       and (e.invoice_id = p_invoice_id or e.adjustment_id = p_adjustment_id)
  ) then
    raise exception 'delivery_retry_not_found' using errcode = 'P0002';
  end if;

  insert into orders.invoice_document_delivery_events (
    invoice_id, adjustment_id, branch_id, actor_id, intent, artifact,
    outcome, provider, request_id, expires_at, recipient_sha256, retry_of
  ) values (
    p_invoice_id, p_adjustment_id, v_branch, auth.uid(), p_intent, p_artifact,
    case when p_intent = 'mock_send' then 'mocked' else 'authorized' end,
    case when p_intent = 'mock_send' then 'mock' else 'private_storage' end,
    p_request_id, p_expires_at,
    v_recipient_hash,
    p_retry_of
  ) on conflict do nothing returning * into v_event;

  if not found then
    v_duplicate := true;
    select * into strict v_event
      from orders.invoice_document_delivery_events e
     where e.actor_id = auth.uid()
       and coalesce(e.invoice_id, e.adjustment_id) = coalesce(p_invoice_id, p_adjustment_id)
       and e.request_id = p_request_id;
    if v_event.intent <> p_intent or v_event.artifact <> p_artifact
       or v_event.expires_at is distinct from p_expires_at
       or v_event.recipient_sha256 is distinct from v_recipient_hash
       or v_event.retry_of is distinct from p_retry_of then
      raise exception 'delivery request id already used' using errcode = '23505';
    end if;
  end if;

  return jsonb_build_object(
    'id', v_event.id,
    'intent', v_event.intent,
    'artifact', v_event.artifact,
    'outcome', v_event.outcome,
    'provider', v_event.provider,
    'created_at', v_event.created_at,
    'expires_at', v_event.expires_at,
    'duplicate', v_duplicate
  );
end;
$fn$;
revoke all on function public.record_invoice_document_delivery(
  uuid, uuid, text, text, uuid, timestamptz, text, uuid
) from public, anon;
grant execute on function public.record_invoice_document_delivery(
  uuid, uuid, text, text, uuid, timestamptz, text, uuid
) to authenticated;

create function public.invoice_document_delivery_history(
  p_invoice_id uuid,
  p_adjustment_id uuid,
  p_limit integer default 25
)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare
  v_context jsonb;
  v_result jsonb;
begin
  if auth.uid() is null or num_nonnulls(p_invoice_id, p_adjustment_id) <> 1 then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_invoice_id is not null then
    v_context := public.invoice_document_access(p_invoice_id);
  else
    v_context := public.invoice_adjustment_document_access(p_adjustment_id);
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', e.id,
      'intent', e.intent,
      'artifact', e.artifact,
      'outcome', e.outcome,
      'provider', e.provider,
      'created_at', e.created_at,
      'expires_at', e.expires_at,
      'retry_of', e.retry_of
    ) order by e.created_at desc, e.id desc), '[]'::jsonb)
    into v_result
    from (
      select e.* from orders.invoice_document_delivery_events e
       where e.actor_id = auth.uid()
         and (e.invoice_id = p_invoice_id or e.adjustment_id = p_adjustment_id)
       order by e.created_at desc, e.id desc
       limit greatest(1, least(coalesce(p_limit, 25), 50))
    ) e;
  return v_result;
end;
$fn$;
revoke all on function public.invoice_document_delivery_history(uuid, uuid, integer)
  from public, anon;
grant execute on function public.invoice_document_delivery_history(uuid, uuid, integer)
  to authenticated;

-- Preserve subscription ownership as well as order ownership at the final
-- signed-URL boundary. The earlier PDF/A migration narrowed this function to
-- orders only, which would strand subscription invoices.
create or replace function public.invoice_document_access(p_invoice_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_result jsonb;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'invoice_id', i.id,
    'invoice_number', i.invoice_number,
    'invoice_type', i.invoice_type,
    'status', i.status,
    'test_only', i.test_only,
    'test_run_id', i.test_run_id,
    'issued_at', i.issued_at,
    'currency_code', i.currency_code,
    'snapshot', i.snapshot,
    'snapshot_sha256', i.snapshot_sha256,
    'phase2_required', j.id is not null or i.invoice_type = 'standard',
    'phase2_test', u.environment <> 'production',
    'phase2_qr', case
      when i.invoice_type <> 'standard'
        or (j.state = 'cleared' and j.cleared_xml is not null)
      then j.qr end,
    'phase2_xml', case
      when i.invoice_type = 'standard'
        and j.state = 'cleared' and j.cleared_xml is not null
        then j.cleared_xml
      when i.invoice_type = 'simplified'
        and j.state = 'reported' and j.signed_xml is not null
        then j.signed_xml
      else null end,
    'document_status', coalesce(d.status, 'pending')
  ) into v_result
  from orders.invoices i
  left join orders.orders o on o.id = i.order_id
  left join subscriptions.subscriptions s on s.id = i.subscription_id
  left join einvoice.jobs j on j.id = i.id
  left join einvoice.units u on u.id = j.unit_id
  left join orders.invoice_documents d on d.invoice_id = i.id
  where i.id = p_invoice_id
    and i.status = 'issued'
    and (i.invoice_type <> 'standard' or
      (j.state = 'cleared' and j.cleared_xml is not null and j.qr is not null))
    and (o.user_id = auth.uid() or s.user_id = auth.uid() or (
      identity.is_staff()
      and identity.has_permission('orders.read')
      and identity.can_manage_branch(i.branch_id)
    ));
  if v_result is null then
    raise exception 'invoice not found' using errcode = 'P0002';
  end if;
  return v_result;
end;
$fn$;
revoke all on function public.invoice_document_access(uuid) from public, anon;
grant execute on function public.invoice_document_access(uuid) to authenticated;

create or replace function public.invoice_adjustment_document_access(
  p_adjustment_id uuid
)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_result jsonb;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  select einvoice.adjustment_document_context(a.id) into v_result
    from orders.invoice_adjustments a
    join orders.invoices i on i.id = a.invoice_id
    left join orders.orders o on o.id = i.order_id
    left join subscriptions.subscriptions s on s.id = i.subscription_id
   where a.id = p_adjustment_id
     and (o.user_id = auth.uid() or s.user_id = auth.uid() or (
       identity.is_staff()
       and identity.has_permission('orders.read')
       and identity.can_manage_branch(i.branch_id)
     ));
  if v_result is null then
    raise exception 'invoice adjustment not found' using errcode = 'P0002';
  end if;
  return v_result;
end;
$fn$;
revoke all on function public.invoice_adjustment_document_access(uuid)
  from public, anon;
grant execute on function public.invoice_adjustment_document_access(uuid)
  to authenticated;

-- Keep the existing customer invoice RPC as the single order lookup, while
-- adding only ZATCA-submitted notes belonging to that same order. Each note's
-- bytes and access URL are still issued by invoice-documents after its own
-- authorization check.
create or replace function public.my_order_invoice(p_order_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_result jsonb;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'invoice_id', i.id,
    'invoice_number', i.invoice_number,
    'invoice_type', i.invoice_type,
    'status', i.status,
    'test_only', i.test_only,
    'test_run_id', i.test_run_id,
    'issued_at', i.issued_at,
    'currency_code', i.currency_code,
    'snapshot', i.snapshot,
    'document_status', coalesce(d.status, 'pending'),
    'document_url', null,
    'adjustments', coalesce((
      select jsonb_agg(jsonb_build_object(
        'adjustment_id', a.id,
        'adjustment_number', a.adjustment_number,
        'document_type', a.adjustment_type,
        'status', j.state,
        'issued_at', a.issued_at,
        'amount', a.amount,
        'currency_code', a.currency_code,
        'document_status', coalesce(ad.status, 'pending'),
        'delivery_history', coalesce((
          select jsonb_agg(jsonb_build_object(
            'intent', e.intent,
            'artifact', e.artifact,
            'outcome', e.outcome,
            'created_at', e.created_at,
            'expires_at', e.expires_at
          ) order by e.created_at desc, e.id desc)
          from orders.invoice_document_delivery_events e
          where e.actor_id = auth.uid() and e.adjustment_id = a.id
        ), '[]'::jsonb)
      ) order by a.issued_at desc, a.id desc)
      from orders.invoice_adjustments a
      join einvoice.jobs j on j.adjustment_id = a.id
      left join orders.invoice_adjustment_documents ad
        on ad.adjustment_id = a.id
      where a.invoice_id = i.id
        and ((i.invoice_type = 'standard' and j.state = 'cleared'
              and j.cleared_xml is not null and j.qr is not null)
          or (i.invoice_type = 'simplified' and j.state = 'reported'
              and j.signed_xml is not null and j.qr is not null))
    ), '[]'::jsonb)
  ) into v_result
    from orders.invoices i
    join orders.orders o on o.id = i.order_id
    left join orders.invoice_documents d on d.invoice_id = i.id
   where o.id = p_order_id and o.user_id = auth.uid()
     and (i.invoice_type <> 'standard' or exists (
       select 1 from einvoice.jobs j
        where j.id = i.id and j.state = 'cleared'
          and j.cleared_xml is not null and j.qr is not null
     ));
  return v_result;
end;
$fn$;
revoke all on function public.my_order_invoice(uuid) from public, anon;
grant execute on function public.my_order_invoice(uuid) to authenticated;

create or replace function public.my_subscription_invoices(p_subscription_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
  if auth.uid() is null or not exists (
    select 1 from subscriptions.subscriptions s
     where s.id = p_subscription_id and s.user_id = auth.uid()
  ) then
    raise exception 'subscription_not_found' using errcode = 'P0002';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'invoice_id', i.id,
      'invoice_number', i.invoice_number,
      'invoice_type', i.invoice_type,
      'status', i.status,
      'issued_at', i.issued_at,
      'currency_code', i.currency_code,
      'snapshot', i.snapshot,
      'snapshot_sha256', i.snapshot_sha256,
      'document_status', coalesce(d.status, 'pending'),
      'delivery_history', coalesce((
        select jsonb_agg(jsonb_build_object(
          'intent', e.intent,
          'artifact', e.artifact,
          'outcome', e.outcome,
          'created_at', e.created_at,
          'expires_at', e.expires_at
        ) order by e.created_at desc, e.id desc)
        from orders.invoice_document_delivery_events e
        where e.actor_id = auth.uid() and e.invoice_id = i.id
      ), '[]'::jsonb),
      'adjustments', coalesce((
        select jsonb_agg(jsonb_build_object(
          'adjustment_id', a.id,
          'adjustment_number', a.adjustment_number,
          'document_type', a.adjustment_type,
          'status', j.state,
          'issued_at', a.issued_at,
          'amount', a.amount,
          'currency_code', a.currency_code,
          'document_status', coalesce(ad.status, 'pending'),
          'delivery_history', coalesce((
            select jsonb_agg(jsonb_build_object(
              'intent', e.intent,
              'artifact', e.artifact,
              'outcome', e.outcome,
              'created_at', e.created_at,
              'expires_at', e.expires_at
            ) order by e.created_at desc, e.id desc)
            from orders.invoice_document_delivery_events e
            where e.actor_id = auth.uid() and e.adjustment_id = a.id
          ), '[]'::jsonb)
        ) order by a.issued_at desc, a.id desc)
        from orders.invoice_adjustments a
        join einvoice.jobs j on j.adjustment_id = a.id
        left join orders.invoice_adjustment_documents ad
          on ad.adjustment_id = a.id
        where a.invoice_id = i.id
          and ((i.invoice_type = 'standard' and j.state = 'cleared'
                and j.cleared_xml is not null and j.qr is not null)
            or (i.invoice_type = 'simplified' and j.state = 'reported'
                and j.signed_xml is not null and j.qr is not null))
      ), '[]'::jsonb)
    ) order by i.issued_at desc, i.id desc)
    from orders.invoices i
    left join orders.invoice_documents d on d.invoice_id = i.id
    where i.subscription_id = p_subscription_id and i.status = 'issued'
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.my_subscription_invoices(uuid) from public, anon;
grant execute on function public.my_subscription_invoices(uuid) to authenticated;
notify pgrst, 'reload schema';

commit;
