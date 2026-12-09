-- Regression: normalized Arabic input must match the same products as its
-- canonical spelling. The test is read-only and expects the standard catalog
-- fixture that includes Americano.
do $test$
declare
  raw_ids uuid[];
  normalized_ids uuid[];
begin
  select array_agg(result.id order by result.id)
    into raw_ids
    from catalog.search_products(
      'أمريكانو', null, null, null, null, 'relevance', 1, 20
    ) as result;

  select array_agg(result.id order by result.id)
    into normalized_ids
    from catalog.search_products(
      core.normalize_ar('أمريكانو'), null, null, null, null, 'relevance', 1, 20
    ) as result;

  if coalesce(cardinality(normalized_ids), 0) = 0 then
    raise exception 'fixture precondition failed: normalized Americano query returned no catalog rows';
  end if;

  if raw_ids is distinct from normalized_ids then
    raise exception 'catalog search did not normalize input before matching';
  end if;
end;
$test$;
