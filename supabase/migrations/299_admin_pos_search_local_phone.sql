-- Let the POS customer search accept the Saudi mobile spelling customers read
-- out (05XXXXXXXX) when profiles are stored in E.164 (+9665XXXXXXXX).
alter function public.admin_pos_customers(text, integer)
  rename to admin_pos_customers_raw;

create or replace function public.admin_pos_customers(
  p_search text default null,
  p_limit integer default 20
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_term text := nullif(btrim(left(coalesce(p_search, ''), 80)), '');
  v_digits text;
begin
  if v_term is not null then
    v_digits := regexp_replace(v_term, '[^0-9]', '', 'g');
    if left(v_digits, 5) = '00966' then
      v_term := '+' || substr(v_digits, 3);
    elsif left(v_digits, 3) = '966' then
      v_term := '+' || v_digits;
    elsif left(v_digits, 2) = '05' and length(v_digits) = 10 then
      v_term := '+966' || substr(v_digits, 2);
    elsif left(v_digits, 1) = '5' and length(v_digits) = 9 then
      v_term := '+966' || v_digits;
    end if;
  end if;
  return public.admin_pos_customers_raw(v_term, p_limit);
end;
$fn$;

comment on function public.admin_pos_customers(text, integer) is
  'Search registered and counter customers; local Saudi mobile numbers are normalized to E.164 before matching.';

revoke all on function public.admin_pos_customers(text, integer) from public, anon;
grant execute on function public.admin_pos_customers(text, integer) to authenticated;
revoke all on function public.admin_pos_customers_raw(text, integer) from public, anon;
