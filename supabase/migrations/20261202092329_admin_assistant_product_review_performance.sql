-- Forward-only release for the owner-authorized AI assistant implementation.

-- Bounded, aggregate-only product review performance for the admin agent.
-- The moderation directory contains review text and customer contact data;
-- this separate RPC deliberately returns neither.
create or replace function public.admin_assistant_product_review_performance(
  p_search text default null, p_limit integer default 10
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_search text := nullif(trim(p_search), '');
begin
  if auth.uid() is null or not identity.is_staff()
     or not identity.has_permission('reviews.moderate') then
    raise exception 'missing review permission' using errcode = '42501';
  end if;
  if p_limit is null or p_limit not between 1 and 20
     or length(coalesce(v_search, '')) > 120 then
    raise exception 'invalid review query' using errcode = '22023';
  end if;
  return (
    with ranked as (
      select p.id as product_id, p.name_ar, p.name_en,
        count(*)::integer as review_count,
        round(avg(r.rating)::numeric, 2) as average_rating,
        count(*) filter (where r.rating <= 2)::integer as low_ratings,
        count(*) filter (where r.is_published)::integer as published,
        count(*) filter (where not r.is_published)::integer as hidden,
        count(*) filter (where r.order_id is not null)::integer as verified,
        max(r.created_at) as last_review_at
      from engagement.product_reviews r
      join catalog.products p on p.id = r.product_id
      where v_search is null or position(lower(v_search) in
        lower(coalesce(p.name_ar, '') || ' ' || coalesce(p.name_en, ''))) > 0
      group by p.id, p.name_ar, p.name_en
      order by low_ratings desc, review_count desc, p.id
      limit p_limit + 1
    )
    select jsonb_build_object(
      'products', coalesce((
        select jsonb_agg(to_jsonb(row) order by row.low_ratings desc,
          row.review_count desc, row.product_id)
        from (select * from ranked limit p_limit) row
      ), '[]'::jsonb),
      'truncated', (select count(*) > p_limit from ranked)
    )
  );
end;
$$;

revoke all on function public.admin_assistant_product_review_performance(text, integer)
  from public, anon;
grant execute on function public.admin_assistant_product_review_performance(text, integer)
  to authenticated;
