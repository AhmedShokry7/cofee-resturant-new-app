-- Forward-only release for the owner-authorized AI assistant implementation.

-- Bounded, privacy-minimized marketing campaign reporting for the admin agent.
create or replace function public.admin_assistant_marketing_campaign_metrics(
  p_limit integer default 20
) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_limit integer := coalesce(p_limit, 20);
begin
  if not identity.is_staff()
     or not identity.has_permission('marketing.read') then
    raise exception 'missing permission: marketing.read' using errcode = '42501';
  end if;
  if v_limit < 1 or v_limit > 50 then
    raise exception 'invalid campaign limit' using errcode = '22023';
  end if;

  return (
    with campaign_rollup as (
      select c.id, c.name, c.channel, c.purpose, c.status, c.scheduled_for,
        c.updated_at,
        coalesce(sum(e.total_recipients), 0)::bigint as recipient_total,
        coalesce(sum(e.sent_count), 0)::bigint as sent_total,
        coalesce(sum(e.failed_count), 0)::bigint as failed_total,
        coalesce(sum(e.unknown_count), 0)::bigint as unknown_total
      from marketing.campaigns c
      left join marketing.campaign_executions e on e.campaign_id = c.id
      group by c.id
    )
    select jsonb_build_object(
      'campaigns_total', (select count(*) from marketing.campaigns),
      'draft', (select count(*) from marketing.campaigns where status = 'draft'),
      'pending_review', (select count(*) from marketing.campaigns where status = 'pending_review'),
      'approved', (select count(*) from marketing.campaigns where status = 'approved'),
      'scheduled', (select count(*) from marketing.campaigns where status = 'scheduled'),
      'processing', (select count(*) from marketing.campaigns where status = 'processing'),
      'completed', (select count(*) from marketing.campaigns where status = 'completed'),
      'failed', (select count(*) from marketing.campaigns where status = 'failed'),
      'cancelled', (select count(*) from marketing.campaigns where status = 'cancelled'),
      'recipient_total', (select coalesce(sum(total_recipients), 0) from marketing.campaign_executions),
      'sent_total', (select coalesce(sum(sent_count), 0) from marketing.campaign_executions),
      'failed_delivery_total', (select coalesce(sum(failed_count), 0) from marketing.campaign_executions),
      'unknown_delivery_total', (select coalesce(sum(unknown_count), 0) from marketing.campaign_executions),
      'campaigns', coalesce((
        select jsonb_agg(jsonb_build_object(
          'name', recent.name,
          'channel', recent.channel,
          'purpose', recent.purpose,
          'status', recent.status,
          'scheduled_for', recent.scheduled_for,
          'updated_at', recent.updated_at,
          'recipient_total', recent.recipient_total,
          'sent_total', recent.sent_total,
          'failed_total', recent.failed_total,
          'unknown_total', recent.unknown_total
        ) order by recent.updated_at desc, recent.name)
        from (select * from campaign_rollup
          order by updated_at desc, name limit v_limit) recent
      ), '[]'::jsonb)
    )
  );
end;
$$;

revoke all on function public.admin_assistant_marketing_campaign_metrics(integer) from public, anon;
grant execute on function public.admin_assistant_marketing_campaign_metrics(integer) to authenticated;

comment on function public.admin_assistant_marketing_campaign_metrics(integer) is
  'Permission-checked campaign lifecycle and delivery aggregates, excluding recipient identities and internal IDs.';
