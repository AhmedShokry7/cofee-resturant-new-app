import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";

const db = new PGlite();
try {
  await db.exec(`
    create role anon;
    create role authenticated;
    create role service_role;
    create schema identity;
    create schema engagement;
    create schema private;
    create table identity.profiles(
      id uuid primary key, full_name text, email text, phone text
    );
    create table engagement.notifications(
      id uuid primary key, campaign_id uuid, user_id uuid not null,
      created_at timestamptz not null
    );
    create table engagement.push_deliveries(
      id uuid primary key,
      notification_id uuid,
      user_id uuid not null,
      platform text not null check (platform in ('ios','android','web')),
      status text not null check (status in ('sent','failed','skipped','invalid_token')),
      provider_message_id text,
      error text,
      created_at timestamptz not null default now()
    );
    create function identity.is_staff() returns boolean language sql as $$ select true $$;
    create function identity.has_permission(text) returns boolean language sql as $$ select true $$;
    create function private.safe_notification_error(p_error text)
    returns text language sql immutable as $$
      select case when p_error in ('no_device_token','push_disabled') then p_error
        when p_error is null then null else 'delivery_failure' end
    $$;
    insert into identity.profiles values
      ('10000000-0000-0000-0000-000000000001','Mona','mona@example.test','123'),
      ('10000000-0000-0000-0000-000000000002','Omar','omar@example.test','456');
    insert into engagement.notifications values
      ('20000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','2026-12-31T10:00:00Z'),
      ('20000000-0000-0000-0000-000000000002','30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000002','2026-12-31T10:01:00Z');
    insert into engagement.push_deliveries values
      ('40000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','android','sent','message-1',null,'2026-12-31T10:02:00Z'),
      ('40000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','ios','failed',null,'token=private-provider-data','2026-12-31T10:03:00Z');
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231241000_notification_delivery_diagnostics.sql",
    import.meta.url,
  )));

  const result = await db.query<{ value: Record<string, unknown> }>(
    `select public.admin_notification_campaign_deliveries(
      '30000000-0000-0000-0000-000000000001', null, 25, 0
    ) as value`,
  );
  const payload = result.rows[0].value as {
    total: number;
    rows: Array<{ customer: { full_name: string }; push: { state: string; last_error: string | null } }>;
  };
  assertEquals(payload.total, 2);
  assertEquals(payload.rows[0].customer.full_name, "Omar");
  assertEquals(payload.rows[0].push.state, "none");
  assertEquals(payload.rows[1].customer.full_name, "Mona");
  assertEquals(payload.rows[1].push.state, "partial");
  assertEquals(payload.rows[1].push.last_error, "delivery_failure");

  await db.exec(`
    insert into engagement.push_deliveries (
      id, notification_id, user_id, platform, status
    ) values (
      '40000000-0000-0000-0000-000000000003',
      '20000000-0000-0000-0000-000000000002',
      '10000000-0000-0000-0000-000000000002', 'unknown', 'failed'
    );
  `);
  console.log("Notification delivery diagnostics contract passed");
} finally {
  await db.close();
}
