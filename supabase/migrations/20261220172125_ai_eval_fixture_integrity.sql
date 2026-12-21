-- Phase 3.3 repairs the fixture using a new migration. The applied Phase 3.2
-- migration remains unchanged; reset/create continue to own only the fixed run.
begin;

alter function ai_eval.create_phase3_2_fixture()
  rename to create_phase3_2_fixture_unchecked_v1;
revoke all on function ai_eval.create_phase3_2_fixture_unchecked_v1()
  from public,anon,authenticated,service_role;

create function ai_eval.create_phase3_2_fixture()
returns void language plpgsql security definer set search_path = '' as $function$
declare v_run uuid := '3c2e0000-0000-4000-8000-000000000001'::uuid;
begin
  perform ai_eval.create_phase3_2_fixture_unchecked_v1();

  -- Distinguish the seed balance from subsequent inventory movements.
  update ai_eval.records set payload=payload||jsonb_build_object('opening_on_hand',0)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000046';
  update ai_eval.records set payload=payload||jsonb_build_object('opening_on_hand',8)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000048';
  update ai_eval.records set payload=payload||jsonb_build_object('opening_on_hand',5)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000049';

  -- Every latte line records the selected size/milk keys used for its price.
  update ai_eval.records set payload=payload||jsonb_build_object('quantity',1,'line_total',12,'selected_options','[]'::jsonb)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000064';
  update ai_eval.records set payload=payload||jsonb_build_object('selected_options',jsonb_build_array('small','oat'))
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000065';
  update ai_eval.records set payload=payload||jsonb_build_object('selected_options','[]'::jsonb)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000066';
  update ai_eval.records set payload=payload||jsonb_build_object('selected_options','[]'::jsonb)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000067';
  update ai_eval.records set payload=payload||jsonb_build_object('quantity',2,'line_total',36,'selected_options',jsonb_build_array('small'))
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000068';
  update ai_eval.records set payload=payload||jsonb_build_object('quantity',1,'line_total',13,'selected_options','[]'::jsonb)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000069';
  update ai_eval.records set payload=payload||jsonb_build_object('unit_price',22,'line_total',22,'selected_options',jsonb_build_array('large'))
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000070';
  update ai_eval.records set payload=payload||jsonb_build_object('quantity',2,'line_total',26,'selected_options','[]'::jsonb)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000071';
  update ai_eval.records set payload=payload||jsonb_build_object('unit_price',22,'line_total',22,'selected_options',jsonb_build_array('large'))
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000072';

  -- Add missing lines so item subtotals match the order snapshots.
  insert into ai_eval.records(id,run_id,branch_id,record_type,payload) values
    ('3c2e0000-0000-4000-8000-000000000092',v_run,'3c2e0000-0000-4000-8000-000000000011','item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000055','product','latte','name','TEST ONLY Latte','quantity',1,'unit_price',18,'line_total',18,'selected_options',jsonb_build_array('small'))),
    ('3c2e0000-0000-4000-8000-000000000093',v_run,'3c2e0000-0000-4000-8000-000000000012','item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000060','product','latte','name','TEST ONLY Latte','quantity',1,'unit_price',19,'line_total',19,'selected_options',jsonb_build_array('small'))),
    ('3c2e0000-0000-4000-8000-000000000094',v_run,'3c2e0000-0000-4000-8000-000000000012','item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000061','product','espresso','name','TEST ONLY Espresso','quantity',1,'unit_price',13,'line_total',13,'selected_options','[]'::jsonb)),
    ('3c2e0000-0000-4000-8000-000000000095',v_run,'3c2e0000-0000-4000-8000-000000000012','item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000062','product','latte','name','TEST ONLY Latte','quantity',1,'unit_price',19,'line_total',19,'selected_options',jsonb_build_array('small'))),
    ('3c2e0000-0000-4000-8000-000000000096',v_run,'3c2e0000-0000-4000-8000-000000000012','item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000063','product','espresso','name','TEST ONLY Espresso','quantity',1,'unit_price',13,'line_total',13,'selected_options','[]'::jsonb));

  update ai_eval.records set payload=payload||jsonb_build_object('subtotal',36,'total',36)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000058';
  update ai_eval.records set payload=payload||jsonb_build_object('subtotal',35,'total',35)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000061';
  update ai_eval.records set payload=payload||jsonb_build_object('subtotal',45,'total',45)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000062';
  update ai_eval.records set payload=payload||jsonb_build_object('subtotal',35,'total',35)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000063';
  update ai_eval.records set payload=payload||jsonb_build_object('amount',36)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000077';
  update ai_eval.records set payload=payload||jsonb_build_object('amount',35)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000079';
  update ai_eval.records set payload=payload||jsonb_build_object('amount',45)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000080';
  update ai_eval.records set payload=payload||jsonb_build_object('amount',35)
   where run_id=v_run and id='3c2e0000-0000-4000-8000-000000000081';
  update ai_eval.records set payload=payload||jsonb_build_object('used',2)
   where run_id=v_run and id in ('3c2e0000-0000-4000-8000-000000000086','3c2e0000-0000-4000-8000-000000000087');
  update ai_eval.records set payload=payload||jsonb_build_object('currency','SAR')
   where run_id=v_run and record_type in ('order','payment');

  if (select count(*) from ai_eval.records where run_id=v_run)<>70 then
    raise exception 'Phase 3.3 fixture row count mismatch';
  end if;
end;
$function$;

revoke all on function ai_eval.create_phase3_2_fixture() from public,anon,authenticated;
grant execute on function ai_eval.create_phase3_2_fixture() to service_role;
select ai_eval.create_phase3_2_fixture();
commit;
