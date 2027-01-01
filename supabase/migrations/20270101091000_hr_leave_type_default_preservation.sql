-- Preserve omitted annual entitlement defaults and audit the full before/after
-- leave-type policy. The settings RPC uses defaults for older callers, so the
-- annual entitlement remains unchanged unless an explicit value is supplied.
create or replace function public.admin_hr_save_leave_type(
  p_id                  uuid default null,
  p_code                text default null,
  p_name_ar             text default null,
  p_name_en             text default null,
  p_requires_document   boolean default false,
  p_is_paid             boolean default true,
  p_tracks_balance      boolean default false,
  p_default_annual_days numeric default null,
  p_is_active           boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_code text := lower(btrim(coalesce(p_code, '')));
  v_name_ar text := left(btrim(coalesce(p_name_ar, '')), 120);
  v_name_en text := left(btrim(coalesce(p_name_en, '')), 120);
  v_id uuid;
  v_old hr.leave_types%rowtype;
  v_new hr.leave_types%rowtype;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if p_default_annual_days is not null and p_default_annual_days < 0 then
    raise exception 'default annual days cannot be negative' using errcode = '22023';
  end if;

  if p_id is null then
    if v_code !~ '^[a-z_]+$' then
      raise exception 'leave type code must be lowercase letters and underscores'
        using errcode = '22023';
    end if;
    if v_name_ar = '' or v_name_en = '' then
      raise exception 'both names are required' using errcode = '22023';
    end if;

    insert into hr.leave_types (
      code, name_ar, name_en, requires_document, is_paid,
      tracks_balance, default_annual_days, is_active
    ) values (
      v_code, v_name_ar, v_name_en, coalesce(p_requires_document, false),
      coalesce(p_is_paid, true), coalesce(p_tracks_balance, false),
      p_default_annual_days, coalesce(p_is_active, true)
    )
    returning * into v_new;
    v_id := v_new.id;
  else
    select * into v_old from hr.leave_types t where t.id = p_id for update;
    if not found then
      raise exception 'leave type not found' using errcode = 'P0002';
    end if;
    if v_name_ar = '' or v_name_en = '' then
      raise exception 'both names are required' using errcode = '22023';
    end if;

    update hr.leave_types
       set name_ar = v_name_ar,
           name_en = v_name_en,
           requires_document = coalesce(p_requires_document, requires_document),
           is_paid = coalesce(p_is_paid, is_paid),
           tracks_balance = coalesce(p_tracks_balance, tracks_balance),
           default_annual_days = coalesce(p_default_annual_days, default_annual_days),
           is_active = coalesce(p_is_active, is_active)
     where id = p_id
     returning * into v_new;
    v_id := v_new.id;
  end if;

  perform identity.audit(
    'hr.leave_type.save',
    'leave_type', v_id,
    case when v_old.id is null then null else jsonb_build_object(
      'code', v_old.code,
      'name_ar', v_old.name_ar,
      'name_en', v_old.name_en,
      'requires_document', v_old.requires_document,
      'is_paid', v_old.is_paid,
      'tracks_balance', v_old.tracks_balance,
      'default_annual_days', v_old.default_annual_days,
      'is_active', v_old.is_active
    ) end,
    jsonb_build_object(
      'code', v_new.code,
      'name_ar', v_new.name_ar,
      'name_en', v_new.name_en,
      'requires_document', v_new.requires_document,
      'is_paid', v_new.is_paid,
      'tracks_balance', v_new.tracks_balance,
      'default_annual_days', v_new.default_annual_days,
      'is_active', v_new.is_active
    ),
    null
  );

  return jsonb_build_object('id', v_id, 'code', v_new.code);
end;
$fn$;

revoke all on function public.admin_hr_save_leave_type(
  uuid, text, text, text, boolean, boolean, boolean, numeric, boolean
) from public, anon;
grant execute on function public.admin_hr_save_leave_type(
  uuid, text, text, text, boolean, boolean, boolean, numeric, boolean
) to authenticated;
