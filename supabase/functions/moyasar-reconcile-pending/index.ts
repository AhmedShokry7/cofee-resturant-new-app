import postgres from "postgres";
import {
  moyasarPaymentUrl,
} from "../_shared/moyasar.ts";
import {
  createHandler,
  type LoadedRecords,
  type PendingIntent,
  type ProviderResult,
} from "./handler.ts";
import { reconciliationKey } from "./provider.ts";

const LOCK_A = 1_472_026;
const LOCK_B = 12_092_026;
const INTENT_START = "2026-11-28T00:00:00Z";
const TRANSACTION_START = "2026-11-26T00:00:00Z";
const COHORT_END = "2026-11-30T00:00:00Z";
const REQUEST_TIMEOUT_MS = 7_500;
const AUTH_TIMEOUT_MS = 5_000;

type Query = (strings: TemplateStringsArray, ...values: unknown[]) => Promise<unknown[]>;
let heldSession: { client: ReturnType<typeof postgres>; query: Query } | null = null;

function databaseUrl(): string {
  const value = Deno.env.get("SUPABASE_DB_URL");
  if (!value) throw new Error("database_unavailable");
  return value;
}

async function getAuthorizedUser(request: Request): Promise<{ id: string } | null> {
  const authorization = request.headers.get("authorization");
  const projectUrl = Deno.env.get("SUPABASE_URL");
  const apiKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!authorization?.startsWith("Bearer ") || !projectUrl || !apiKey) return null;
  const response = await fetch(`${projectUrl}/auth/v1/user`, {
    headers: { Authorization: authorization, apikey: apiKey },
    signal: AbortSignal.timeout(AUTH_TIMEOUT_MS),
  });
  if (!response.ok) return null;
  const user: unknown = await response.json();
  if (!user || typeof user !== "object" || Array.isArray(user)) return null;
  const id = (user as Record<string, unknown>).id;
  return typeof id === "string" && /^[0-9a-f-]{36}$/i.test(id) ? { id } : null;
}

async function ownerAndLock(userId: string): Promise<"owner" | "forbidden" | "locked"> {
  const client = postgres(databaseUrl(), {
    max: 1,
    connect_timeout: 5,
    idle_timeout: 10,
    prepare: false,
  });
  const connection = await client.reserve();
  try {
    await connection`set statement_timeout = '5000ms'`;
    const owner = await connection`
      select exists (
        select 1
        from identity.staff_members sm
        join identity.staff_roles sr on sr.staff_id = sm.id
        join identity.roles r on r.id = sr.role_id
        where sm.user_id = ${userId}::uuid
          and sm.status = 'active'
          and r.code = 'owner'
          and sr.branch_id is null
      ) as is_owner
    ` as Array<{ is_owner: boolean }>;
    if (!owner[0]?.is_owner) {
      connection.release();
      await client.end({ timeout: 1 });
      return "forbidden";
    }
    if (heldSession) {
      connection.release();
      await client.end({ timeout: 1 });
      return "locked";
    }
    const lock = await connection`
      select pg_try_advisory_lock(${LOCK_A}, ${LOCK_B}) as acquired
    ` as Array<{ acquired: boolean }>;
    if (!lock[0]?.acquired) {
      connection.release();
      await client.end({ timeout: 1 });
      return "locked";
    }
    // Keep this session-level advisory lock for the lifetime of the temporary
    // deployment. It blocks other isolates and repeated calls until removal.
    heldSession = { client, query: connection as Query };
    return "owner";
  } catch (error) {
    connection.release();
    await client.end({ timeout: 1 });
    throw error;
  }
}

async function loadRecords(): Promise<LoadedRecords> {
  const query = heldSession?.query;
  if (!query) throw new Error("lock_unavailable");
  const intents = await query`
    select payment_id::text as provider_id, status as local_status,
      amount::text as amount, currency_code as currency,
      order_id::text as order_id
    from public.moyasar_checkout_intents
    where status = 'pending'
      and created_at >= ${INTENT_START}::timestamptz
      and created_at < ${COHORT_END}::timestamptz
    order by created_at, payment_id
    limit 5
  ` as Array<Record<string, unknown>>;
  const transactions = await query`
    select provider_reference as provider_id, status as local_status,
      amount::text as amount, currency_code as currency,
      order_id::text as order_id
    from payments.payment_transactions
    where provider = 'moyasar' and status = 'pending'
      and created_at >= ${TRANSACTION_START}::timestamptz
      and created_at < ${COHORT_END}::timestamptz
    order by created_at, id
    limit 9
  ` as Array<Record<string, unknown>>;
  const orderIds = [...new Set([...intents, ...transactions]
    .map((row) => typeof row.order_id === "string" ? row.order_id : null)
    .filter((id): id is string => Boolean(id)))];
  const orders = new Map<string, string>();
  for (const orderId of orderIds) {
    const rows = await query`
      select payment_status::text as payment_status
      from orders.orders where id = ${orderId}::uuid limit 1
    ` as Array<{ payment_status: string }>;
    if (rows[0]) orders.set(orderId, rows[0].payment_status);
  }
  const mapRow = (row: Record<string, unknown>, orderRequired: boolean): PendingIntent => {
    const orderId = typeof row.order_id === "string" ? row.order_id : null;
    return {
      providerId: typeof row.provider_id === "string" ? row.provider_id : null,
      localStatus: String(row.local_status ?? "unknown"),
      amount: String(row.amount ?? ""),
      currency: String(row.currency ?? ""),
      orderId,
      orderRequired,
      orderExists: Boolean(orderId && orders.has(orderId)),
      orderPaymentStatus: orderId ? orders.get(orderId) ?? null : null,
    };
  };
  return {
    intents: intents.map((row) => mapRow(row, false)),
    transactions: transactions.map((row) => mapRow(row, true)),
  };
}

async function getPayment(id: string): Promise<ProviderResult> {
  const key = reconciliationKey();
  const response = await fetch(moyasarPaymentUrl(id), {
    method: "GET",
    headers: { Authorization: `Basic ${btoa(`${key}:`)}` },
    signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
  });
  if (!response.ok) throw new Error("provider_unavailable");
  const value: unknown = await response.json();
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    throw new Error("provider_unavailable");
  }
  const payment = value as Record<string, unknown>;
  if (payment.id !== id || typeof payment.status !== "string" ||
    typeof payment.currency !== "string" || typeof payment.amount !== "number") {
    throw new Error("provider_unavailable");
  }
  return {
    status: payment.status,
    amount: payment.amount,
    currency: payment.currency,
  };
}

const handler = createHandler({
  getUser: getAuthorizedUser,
  ownerAndLock,
  loadRecords,
  getPayment,
});

Deno.serve(handler);
