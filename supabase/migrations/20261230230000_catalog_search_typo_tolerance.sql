create or replace function catalog.search_products(
  p_query       text default null,
  p_branch_id   uuid default null,
  p_category_id uuid default null,
  p_min_price   numeric default null,
  p_max_price   numeric default null,
  p_sort        text default 'relevance',
  p_page        integer default 1,
  p_page_size   integer default 20
)
returns table (
  id uuid,
  slug text,
  name_ar text,
  name_en text,
  description_ar text,
  description_en text,
  image_url text,
  base_price numeric,
  effective_price numeric,
  is_available boolean,
  category_id uuid,
  category_name_ar text,
  category_name_en text,
  rank real,
  total_count bigint,
  regular_price numeric,
  discount_percentage numeric
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_q text;
  v_page integer := greatest(coalesce(p_page, 1), 1);
  v_size integer := least(greatest(coalesce(p_page_size, 20), 1), 100);
  v_offset integer;
begin
  v_q := nullif(core.normalize_ar(btrim(coalesce(p_query, ''))), '');
  -- The normalizer reduces three repeated letters to one. Keep a doubled
  -- English consonant available for words like latte and coffee.
  if p_query ~* '([a-z])\1{2,}' then
    v_q := nullif(core.normalize_ar(regexp_replace(lower(p_query), '([a-z])\1{2,}', '\1\1', 'g')), '');
  end if;
  v_offset := (v_page - 1) * v_size;

  return query
  with candidates as materialized (
    select
      p.id, p.slug, p.name_ar, p.name_en, p.description_ar, p.description_en,
      p.image_url, p.base_price, p.category_id,
      c.name_ar as cname_ar, c.name_en as cname_en,
      coalesce(pp.unit_price, p.base_price) as eff_price,
      coalesce(pp.regular_price, p.base_price) as reg_price,
      coalesce(pp.discount_percentage, 0) as disc_pct,
      coalesce(pp.is_available, p.is_active, false) as avail,
      case
        when v_q is null then 0::real
        when v_q in (names.ar, names.en) then 100::real
        when v_q = any(names.aliases) then 95::real
        when names.ar like v_q || ' %' or names.en like v_q || ' %' then 90::real
        when ' ' || names.words || ' ' like '% ' || v_q || ' %' then 85::real
        when ' ' || names.words like '% ' || v_q || '%' then 80::real
        when matches.quality > 0 then
          40 + matches.quality * 20
             + case when position(' ' in v_q) = 0
                     and (position(' ' in names.ar) = 0 or position(' ' in names.en) = 0)
                    then 10 else 0 end
        when names.words like '%' || v_q || '%' then 35::real
        when ps.body_norm like '%' || v_q || '%' then 30::real
        -- Use document similarity only for distinctive long words. A shared
        -- prefix in a description should not outrank a corrected product name.
        when char_length(v_q) >= 6 and position(' ' in v_q) = 0
             and extensions.strict_word_similarity(v_q, ps.body_norm) >= 0.62
          then extensions.strict_word_similarity(v_q, ps.body_norm) * 20
      end as rnk
    from catalog.products p
    join catalog.categories c on c.id = p.category_id
    left join catalog.product_search ps on ps.product_id = p.id
    left join lateral catalog.promotional_price(p_branch_id, p.id) pp on true
    cross join lateral (
      select case when v_q is not null then core.normalize_ar(p.name_ar) end as ar,
             case when v_q is not null then core.normalize_ar(p.name_en) end as en,
             array(select a.alias_normalized from catalog.product_aliases a
                   where v_q is not null and a.product_id = p.id) as aliases
      offset 0
    ) labels
    cross join lateral (
      select labels.*, concat_ws(' ', labels.ar, labels.en,
                                array_to_string(labels.aliases, ' ')) as words
      offset 0
    ) names
    -- Every query word must match. Single edits cover missing, additional,
    -- substituted and transposed adjacent letters without another extension.
    left join lateral (
      select min(best.score) as quality
      from unnest(string_to_array(v_q, ' ')) as query_word(q)
      cross join lateral (
        select coalesce(max(case
          when w = q then 1::real
          when char_length(q) between 4 and 24
               and abs(char_length(q) - char_length(w)) <= 1
               and exists (
                 select 1 from generate_series(1, least(char_length(q),char_length(w)) + 1) i
                 where left(q,i-1) = left(w,i-1)
                   and case
                     when char_length(q) < char_length(w) then substr(q,i) = substr(w,i+1)
                     when char_length(q) > char_length(w) then substr(q,i+1) = substr(w,i)
                     else substr(q,i+1) = substr(w,i+1)
                       or (substr(q,i,2) = reverse(substr(w,i,2))
                           and substr(q,i+2) = substr(w,i+2))
                   end
               ) then 0.9::real
          -- Alternate Arabic spellings of borrowed words, e.g. كروسان / كرواسون.
          when char_length(q) >= 6 and q ~ '^[ء-ي]+$'
               and char_length(translate(q,'اوي','')) >= 4
               and translate(q,'اوي','') = translate(w,'اوي','') then 0.75::real
          when char_length(q) >= 6 and extensions.similarity(q,w) >= 0.48
            then extensions.similarity(q,w)
        end),0::real) as score
        from unnest(string_to_array(names.words, ' ')) as product_word(w)
      ) best
    ) matches on true
    where p.is_active and p.archived_at is null
      and (p_category_id is null or p.category_id = p_category_id)
      and (p_min_price is null or coalesce(pp.unit_price, p.base_price) >= p_min_price)
      and (p_max_price is null or coalesce(pp.unit_price, p.base_price) <= p_max_price)
  ), scored as (
    select * from candidates where rnk is not null
  )
  select
    s.id, s.slug, s.name_ar, s.name_en, s.description_ar, s.description_en,
    s.image_url, s.base_price, round(s.eff_price, 2), s.avail,
    s.category_id, s.cname_ar, s.cname_en,
    round(s.rnk::numeric, 4)::real,
    (select count(*) from scored),
    round(s.reg_price, 2), round(s.disc_pct, 2)
  from scored s
  order by
    case when p_sort = 'priceLowHigh' then s.eff_price end asc nulls last,
    case when p_sort = 'priceHighLow' then s.eff_price end desc nulls last,
    case when p_sort = 'nameAsc' then s.name_en end asc nulls last,
    case when p_sort = 'relevance' or p_sort is null then s.rnk end desc,
    s.name_en asc, s.id asc
  limit v_size offset v_offset;
end;
$fn$;
