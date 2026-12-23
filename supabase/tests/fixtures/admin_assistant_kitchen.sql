\ir admin_assistant_branch.sql

-- Exercise the normal ticket trigger for a confirmed pickup order.
insert into orders.orders(
  order_number, branch_id, fulfillment_type, status, subtotal, grand_total,
  idempotency_key
) values (
  'ASSISTANT-TEST-01', :'assistant_branch_id', 'pickup', 'confirmed', 25, 25,
  'assistant-fixture-kitchen-ticket'
) returning id as assistant_order_id \gset
