-- Match partial Saudi mobile prefixes in the POS when profiles are stored in
-- E.164 form. For example, 05604 becomes +9665604 and still uses the existing
-- substring matching in admin_pos_customers_raw.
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
    elsif left(v_digits, 2) = '05' and length(v_digits) between 3 and 10 then
      v_term := '+966' || substr(v_digits, 2);
    elsif left(v_digits, 1) = '5' and length(v_digits) between 2 and 9 then
      v_term := '+966' || v_digits;
    end if;
  end if;
  return public.admin_pos_customers_raw(v_term, p_limit);
end;
$fn$;

comment on function public.admin_pos_customers(text, integer) is
  'Search registered and counter customers; partial local Saudi mobile prefixes are normalized to E.164 before matching.';

revoke all on function public.admin_pos_customers(text, integer) from public, anon;
grant execute on function public.admin_pos_customers(text, integer) to authenticated;
