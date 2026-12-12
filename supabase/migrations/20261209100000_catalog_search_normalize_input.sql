-- Normalize the customer query once before matching indexed, normalized
-- product_search documents and product aliases.
--
-- Migration 133 computed core.normalize_ar(v_q) in a CTE but continued to use
-- v_q (the raw input) for matching and ranking. This made equivalent Arabic
-- spellings such as أ/ا miss results. The replacement keeps the signature,
-- security-definer boundary, search_path, and grants unchanged.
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
  v_offset := (v_page - 1) * v_size;

  return query
  with scored as (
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
        when ps.body_norm = v_q then 100::real
        when ps.body_norm like v_q || ' %' then 60::real
        when ps.body_norm like '% ' || v_q || ' %' then 40::real
        else extensions.similarity(ps.body_norm, v_q) * 20
      end + coalesce(
        (select max(extensions.similarity(a.alias_normalized, v_q)) * 30
           from catalog.product_aliases a
          where a.product_id = p.id), 0
      ) as rnk
    from catalog.products p
    join catalog.categories c on c.id = p.category_id
    left join catalog.product_search ps on ps.product_id = p.id
    left join lateral catalog.promotional_price(p_branch_id, p.id) pp on true
    where p.is_active and p.archived_at is null
      and (p_category_id is null or p.category_id = p_category_id)
      and (p_min_price is null or coalesce(pp.unit_price, p.base_price) >= p_min_price)
      and (p_max_price is null or coalesce(pp.unit_price, p.base_price) <= p_max_price)
      and (
        v_q is null
        or ps.body_norm like '%' || v_q || '%'
        or extensions.similarity(ps.body_norm, v_q) > 0.25
        or exists (
          select 1 from catalog.product_aliases a
          where a.product_id = p.id
            and (a.alias_normalized like '%' || v_q || '%'
                 or extensions.similarity(a.alias_normalized, v_q) > 0.3)
        )
      )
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
    s.name_en asc
  limit v_size offset v_offset;
end;
$fn$;
