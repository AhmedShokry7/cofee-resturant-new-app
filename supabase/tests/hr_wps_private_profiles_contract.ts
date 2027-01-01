import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
import { pgcrypto } from "npm:@electric-sql/pglite@0.6.4/contrib/pgcrypto";
const db = new PGlite({ extensions: { pgcrypto } });
const staff = "00000000-0000-0000-0000-000000000011";
const outside = "00000000-0000-0000-0000-000000000012";
const run = "00000000-0000-0000-0000-000000000021";
try {
  await db.exec(
    `create role anon; create role authenticated; create role service_role;
create schema extensions; create extension pgcrypto with schema extensions;
create schema vault; create schema identity; create schema hr;
create view vault.decrypted_secrets as select 'synthetic-contract-key-not-production'::text as decrypted_secret, 'hr_wps_pii_encryption_key'::text as name, now() as created_at;
create table identity.permissions(id text generated always as (code) stored,code text primary key,name_ar text,name_en text,description text);
create table identity.staff_members(id uuid primary key,status text not null,full_name text not null);
create function identity.manages_all_branches() returns boolean language sql as $$ select coalesce(current_setting('hr.all_branches',true),'false')='true' $$;
create function identity.has_permission(text) returns boolean language sql as $$ select coalesce(current_setting($1,true),'false')='true' $$;
create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language plpgsql as $$begin return; end$$;
create function hr.require_permission(text) returns uuid language plpgsql as $$begin if coalesce(current_setting($1,true),'false')<>'true' then raise insufficient_privilege; end if; return '00000000-0000-0000-0000-000000000099'; end$$;
create function hr.assert_staff_access(uuid) returns void language plpgsql as $$begin if $1<>'${staff}'::uuid then raise insufficient_privilege; end if; end$$;
create function hr.can_access_staff(uuid) returns boolean language sql as $$select $1='${staff}'::uuid$$;
create table hr.payroll_runs(id uuid primary key,period_year int,period_month int,status text);
create table hr.payroll_statements(run_id uuid,staff_id uuid,currency_code text,basic_salary numeric not null default 0,gross numeric not null default 0,deductions_total numeric not null default 0,net numeric not null default 0,id uuid default gen_random_uuid());
create table hr.payroll_line_items(statement_id uuid,source_type text,label text,amount numeric);
insert into identity.staff_members values('${staff}','active','Synthetic Worker One'),('${outside}','active','Synthetic Worker Two'),('00000000-0000-0000-0000-000000000099','active','Synthetic Manager');
insert into hr.payroll_runs values('${run}',2026,11,'approved');
insert into hr.payroll_statements(run_id,staff_id,currency_code) values('${run}','${staff}','SAR'),('${run}','${outside}','SAR');`,
  );
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231193000_hr_wps_private_payment_profiles.sql",
        import.meta.url,
      ),
    ),
  );
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231210200_hr_wps_standard_file_export.sql",
        import.meta.url,
      ),
    ),
  );

  await db.exec(
    "set role authenticated; set hr.payroll.wps.manage='true'; set hr.payroll.wps.export='true'; set hr.payroll.read='true'; set hr.all_branches='true'",
  );
  let readiness = await db.query<
    {
      ready: boolean;
      staff_count: number;
      missing_staff_profile_count: number;
      non_sar_statement_count?: number;
    }
  >(
    "select (public.admin_hr_wps_readiness($1::uuid)->>'ready')::boolean as ready, (public.admin_hr_wps_readiness($1::uuid)->>'staff_count')::int as staff_count, (public.admin_hr_wps_readiness($1::uuid)->>'missing_staff_profile_count')::int as missing_staff_profile_count",
    [run],
  );
  if (
    readiness.rows[0].ready || readiness.rows[0].staff_count !== 1 ||
    readiness.rows[0].missing_staff_profile_count !== 1
  ) {
    throw Error(
      `Unexpected initial readiness: ${JSON.stringify(readiness.rows[0])}`,
    );
  }

  try {
    await db.query(
      "select public.admin_hr_wps_save_establishment($1,$2,$3,$4)",
      ["SAB", "1234567890", "1-1-1", "SA0380000000608010167519"],
    );
    throw Error("Invalid establishment SARIE code was accepted");
  } catch (e) {
    if (
      e instanceof Error &&
      e.message === "Invalid establishment SARIE code was accepted"
    ) throw e;
  }
  await db.query(
    "select public.admin_hr_wps_save_establishment($1,$2,$3,$4)",
    ["SABB", "1234567890", "1-1-1", "SA0380000000608010167519"],
  );
  await db.query(
    "select public.admin_hr_wps_save_employee_profile($1,$2,$3,$4,$5,$6,$7)",
    [
      staff,
      "SABB",
      "Synthetic Saudi Bank",
      "SA0380000000608010167527",
      "Synthetic Worker One",
      "national_id",
      "1000000001",
    ],
  );
  const profile = await db.query<
    { worker_iban: string; worker_id: string; worker_legal_name: string }
  >(
    "select p->>'worker_iban' as worker_iban, p->>'worker_id' as worker_id, p->>'worker_legal_name' as worker_legal_name from (select public.admin_hr_wps_employee_profile($1::uuid) p) q",
    [staff],
  );
  if (
    profile.rows[0].worker_iban !== "SA0380000000608010167527" ||
    profile.rows[0].worker_id !== "1000000001" ||
    profile.rows[0].worker_legal_name !== "Synthetic Worker One"
  ) {
    throw Error("Encrypted WPS profile did not round-trip");
  }
  readiness = await db.query(
    "select (public.admin_hr_wps_readiness($1::uuid)->>'ready')::boolean as ready, (public.admin_hr_wps_readiness($1::uuid)->>'staff_count')::int as staff_count, (public.admin_hr_wps_readiness($1::uuid)->>'non_sar_statement_count')::int as non_sar_statement_count",
    [run],
  );
  if (
    readiness.rows[0].ready !== true || readiness.rows[0].staff_count !== 1 ||
    readiness.rows[0].non_sar_statement_count !== 0
  ) {
    throw Error(`Unexpected ready state: ${JSON.stringify(readiness.rows[0])}`);
  }

  await db.exec("reset role");
  await db.exec(
    `update hr.payroll_statements set basic_salary=1000,gross=1200,deductions_total=100,net=1100 where staff_id='${staff}';
    delete from hr.payroll_statements where staff_id='${outside}';
    insert into hr.payroll_line_items values((select id from hr.payroll_statements where staff_id='${staff}'),'compensation','@housing_allowance',200);`,
  );
  await db.exec(
    "set role authenticated; set hr.payroll.wps.manage='true'; set hr.payroll.wps.export='true'; set hr.payroll.read='true'; set hr.all_branches='true'",
  );
  const valueDate = (await db.query<{ value_date: string }>(
    "select current_date::text as value_date",
  )).rows[0].value_date;
  const wps = await db.query<
    { content: string; total_net: number; worker_count: number; sha256: string }
  >(
    "select r->>'content' content,(r->>'total_net')::numeric total_net,(r->>'worker_count')::int worker_count,r->>'sha256' sha256 from (select public.admin_hr_wps_generate_file($1::uuid,'HR20261101',$2::date) r) q",
    [run, valueDate],
  );
  const text = wps.rows[0].content;
  for (
    const tag of [
      "[DEST-ID]SABB",
      "[32A-CCY]SAR",
      `[32A-VAL]${valueDate.replaceAll("-", "")}`,
      "[32A-AMT]1100,00",
      "[FILE-REF]HR20261101",
      "[MOL-BAS]1000,00",
      "[MOL-HAL]200,00",
      "[MOL-OEA]0,00",
      "[MOL-DED]100,00",
      "[MOL-ID]1000000001",
    ]
  ) {
    if (!text.includes(tag)) {
      throw Error(`WPS file missing or misformatted ${tag}`);
    }
  }
  if (
    Number(wps.rows[0].total_net) !== 1100 || wps.rows[0].worker_count !== 1 ||
    !text.includes("\r\n") || !text.includes("\t")
  ) {
    throw Error("WPS file totals or TAB/CRLF format were incorrect");
  }
  await db.query(
    "select public.admin_hr_wps_save_employee_profile($1,$2,$3,$4,$5,$6,$7)",
    [
      staff,
      "SABB",
      "Synthetic Saudi Bank",
      "SA0380000000608010167535",
      "Synthetic Worker One",
      "national_id",
      "1000000001",
    ],
  );
  const retry = await db.query<{ content: string; sha256: string }>(
    "select r->>'content' content,r->>'sha256' sha256 from (select public.admin_hr_wps_generate_file($1::uuid,'HR20261101',$2::date) r) q",
    [run, valueDate],
  );
  if (
    retry.rows[0].content !== text ||
    retry.rows[0].sha256 !== wps.rows[0].sha256
  ) throw Error("WPS redownload did not return the original unchanged file");
  try {
    await db.query(
      "select public.admin_hr_wps_generate_file($1::uuid,'HR20261102',$2::date)",
      [run, valueDate],
    );
    throw Error("A second WPS reference for the same run was accepted");
  } catch (e) {
    if (
      e instanceof Error &&
      e.message === "A second WPS reference for the same run was accepted"
    ) throw e;
  }
  await db.exec("set hr.all_branches='false'");
  const partialReadiness = await db.query<
    { all_branch_scope: boolean; ready: boolean }
  >(
    "select (public.admin_hr_wps_readiness($1::uuid)->>'all_branch_scope')::boolean all_branch_scope,(public.admin_hr_wps_readiness($1::uuid)->>'ready')::boolean ready",
    [run],
  );
  if (
    partialReadiness.rows[0].all_branch_scope || partialReadiness.rows[0].ready
  ) throw Error("Partial scope was reported WPS-ready");
  try {
    await db.query(
      "select public.admin_hr_wps_generate_file($1::uuid,'HR20261103',$2::date)",
      [run, valueDate],
    );
    throw Error("Partial branch WPS export was accepted");
  } catch (e) {
    if (
      e instanceof Error &&
      e.message === "Partial branch WPS export was accepted"
    ) throw e;
  }
  await db.exec(
    "set hr.all_branches='true'; set hr.payroll.wps.export='false'",
  );
  try {
    await db.query(
      "select public.admin_hr_wps_generate_file($1::uuid,'HR20261103',$2::date)",
      [run, valueDate],
    );
    throw Error("WPS export without dedicated permission was accepted");
  } catch (e) {
    if (
      e instanceof Error &&
      e.message === "WPS export without dedicated permission was accepted"
    ) throw e;
  }
  await db.exec("set hr.payroll.wps.export='true'");
  await db.exec(
    `reset role; update hr.payroll_runs set status='paid' where id='${run}';`,
  );
  await db.exec(
    "set role authenticated; set hr.payroll.wps.manage='true'; set hr.payroll.wps.export='true'; set hr.payroll.read='true'; set hr.all_branches='true'",
  );
  try {
    await db.query(
      "select public.admin_hr_wps_generate_file($1::uuid,'HR20261103',$2::date)",
      [run, valueDate],
    );
    throw Error("WPS file for a paid run was accepted");
  } catch (e) {
    if (
      e instanceof Error && e.message === "WPS file for a paid run was accepted"
    ) throw e;
  }

  await db.exec("reset role");
  const stored = await db.query<
    {
      encrypted: boolean;
      visible_iban: boolean;
      visible_id: boolean;
      encrypted_wps_content: boolean;
    }
  >(
    `select position('SA0380000000608010167527' in encode(worker_iban_cipher,'hex'))=0 as encrypted,
      exists(select 1 from information_schema.columns where table_schema='hr' and table_name='wps_employee_payment_profiles' and column_name='worker_iban') as visible_iban,
      exists(select 1 from information_schema.columns where table_schema='hr' and table_name='wps_employee_payment_profiles' and column_name='worker_id') as visible_id,
      position('Synthetic Worker One' in encode((select content_cipher from hr.wps_exports where run_id='${run}'),'hex'))=0 as encrypted_wps_content
     from hr.wps_employee_payment_profiles where staff_id=$1`,
    [staff],
  );
  if (
    !stored.rows[0].encrypted || stored.rows[0].visible_iban ||
    stored.rows[0].visible_id || !stored.rows[0].encrypted_wps_content
  ) {
    throw Error(
      "Private IBAN or identity data were stored as plaintext columns",
    );
  }

  await db.exec(
    "set role authenticated; set hr.payroll.wps.manage='true'; set hr.payroll.wps.export='true'; set hr.payroll.read='true'; set hr.all_branches='true'",
  );
  try {
    await db.query(
      "select worker_iban_cipher from hr.wps_employee_payment_profiles where staff_id=$1",
      [staff],
    );
    throw Error("Authenticated direct table read was accepted");
  } catch (e) {
    if (
      e instanceof Error &&
      e.message === "Authenticated direct table read was accepted"
    ) throw e;
  }
  for (
    const args of [
      [
        outside,
        "SABB",
        "Synthetic Saudi Bank",
        "SA0380000000608010167527",
        "Synthetic Worker Two",
        "national_id",
        "1000000002",
      ],
      [
        staff,
        "SABB",
        "Synthetic Saudi Bank",
        "SA0380000000608010167527",
        "Synthetic Worker One",
        "iqama",
        "1000000001",
      ],
      [
        staff,
        "SAB",
        "Synthetic Saudi Bank",
        "SA0380000000608010167527",
        "Synthetic Worker One",
        "national_id",
        "1000000001",
      ],
    ]
  ) {
    try {
      await db.query(
        "select public.admin_hr_wps_save_employee_profile($1,$2,$3,$4,$5,$6,$7)",
        args,
      );
      throw Error("Out-of-scope or invalid WPS profile was accepted");
    } catch (e) {
      if (
        e instanceof Error &&
        e.message === "Out-of-scope or invalid WPS profile was accepted"
      ) throw e;
    }
  }
  await db.exec("reset role");
  await db.exec(
    `update hr.payroll_statements set currency_code='USD' where staff_id='${staff}'`,
  );
  await db.exec(
    "set role authenticated; set hr.payroll.wps.manage='true'; set hr.payroll.wps.export='true'; set hr.payroll.read='true'; set hr.all_branches='true'",
  );
  const nonSar = await db.query<
    { ready: boolean; non_sar_statement_count: number }
  >(
    "select (public.admin_hr_wps_readiness($1::uuid)->>'ready')::boolean as ready, (public.admin_hr_wps_readiness($1::uuid)->>'non_sar_statement_count')::int as non_sar_statement_count",
    [run],
  );
  if (nonSar.rows[0].ready || nonSar.rows[0].non_sar_statement_count !== 1) {
    throw Error("A non-SAR payroll statement was reported as WPS-ready");
  }
  await db.exec("reset role; set role anon");
  try {
    await db.query("select public.admin_hr_wps_employee_profile($1::uuid)", [
      staff,
    ]);
    throw Error("Anonymous WPS profile access was accepted");
  } catch (e) {
    if (
      e instanceof Error &&
      e.message === "Anonymous WPS profile access was accepted"
    ) throw e;
  }
  console.log(
    "WPS profile encryption, readiness, standard bank file, duplicate prevention, role denial, branch scope and input validation passed",
  );
} finally {
  await db.close();
}
