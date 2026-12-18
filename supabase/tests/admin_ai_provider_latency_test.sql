-- Rollback-only scenario for successful provider-call latency aggregation.
\set ON_ERROR_STOP on
begin;

set local role service_role;
select public.record_assistant_provider_usage('latency_test_probe', 'test-model', 4, 2, 6);
select public.record_assistant_provider_latency('latency_test_probe', 'test-model', 120);
select public.record_assistant_provider_latency('latency_test_probe', 'test-model', 180);

do $$
declare v_denied boolean := false;
begin
  begin
    perform public.record_assistant_provider_latency('latency_test_probe', 'test-model', -1);
  exception when sqlstate '22023' then v_denied := true;
  end;
  if not v_denied then raise exception 'invalid latency was accepted'; end if;
end;
$$;

reset role;
do $$
declare v_row record;
begin
  select request_count, latency_sample_count, latency_total_ms
    into v_row
    from ai.assistant_provider_usage_daily
   where usage_date = (now() at time zone 'UTC')::date
     and provider = 'latency_test_probe' and model = 'test-model';
  if v_row.request_count is distinct from 1
     or v_row.latency_sample_count is distinct from 2
     or v_row.latency_total_ms is distinct from 300 then
    raise exception 'provider latency aggregate is incorrect';
  end if;
end;
$$;

rollback;
