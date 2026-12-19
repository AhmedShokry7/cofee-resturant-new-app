-- Restore the payment suspension control row if it was removed. The entry
-- gate and the payment intent trigger both require this singleton record.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

INSERT INTO payments.moyasar_payment_control(singleton, suspended)
VALUES (true, false)
ON CONFLICT (singleton) DO NOTHING;

COMMIT;
