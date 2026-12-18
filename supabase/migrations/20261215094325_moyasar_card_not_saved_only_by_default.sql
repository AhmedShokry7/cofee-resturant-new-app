-- The generic Credit / Debit Card method is the new-card flow. Saved cards
-- are selected and charged through their separate tokenized path. The legacy
-- reference seed marked this general card method as saved-card-only, which
-- causes current clients and the Moyasar prepare function to reject it before
-- the checkout quote. Correct only the untouched seeded default; preserve a
-- later explicit Admin setting (updated_at differs from the seed timestamp).
begin;
set local lock_timeout='2s';
set local statement_timeout='15s';

update payments.payment_methods
   set requires_saved_card=false,
       updated_at=clock_timestamp()
 where code='card'
   and is_active is true
   and is_online is true
   and requires_saved_card is true
   and created_at=updated_at;

commit;
