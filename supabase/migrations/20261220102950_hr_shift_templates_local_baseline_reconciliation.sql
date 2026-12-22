-- The hosted HR schema already contains shift templates, but the checked-in
-- clean-install chain reaches the schedule-pattern migration without creating
-- its referenced table. Keep this forward-only bridge idempotent for a hosted
-- database where the table and its rows already exist.

create table if not exists hr.shift_templates (
  id              uuid primary key default extensions.gen_random_uuid(),
  name            text not null check (btrim(name) <> '' and length(name) <= 80),
  start_minute    smallint not null check (start_minute between 0 and 1439),
  end_minute      smallint not null check (end_minute between 0 and 1439),
  break_minutes   integer not null default 0 check (break_minutes between 0 and 240),
  branch_id       uuid references core.branches(id) on delete restrict,
  is_archived     boolean not null default false,
  created_by      uuid references identity.staff_members(id) on delete restrict,
  updated_by      uuid references identity.staff_members(id) on delete restrict,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  weekdays        smallint[] not null default array[7, 1, 2, 3, 4]::smallint[],
  constraint ck_shift_template_duration check (
    (case when end_minute <= start_minute then end_minute + 1440
          else end_minute::integer end - start_minute) between 1 and 1440
    and break_minutes <
      (case when end_minute <= start_minute then end_minute + 1440
            else end_minute::integer end - start_minute)
  ),
  constraint shift_templates_weekdays_valid check (
    cardinality(weekdays) between 1 and 7
    and weekdays <@ array[1, 2, 3, 4, 5, 6, 7]::smallint[]
  )
);

create index if not exists ix_hr_shift_templates_branch_active
  on hr.shift_templates (branch_id, lower(name), id)
  where not is_archived;

alter table hr.shift_templates enable row level security;
revoke all on table hr.shift_templates from public, anon, authenticated;

comment on table hr.shift_templates is
  'Reusable branch-scoped weekly schedule patterns. Access only through HR RPCs.';
