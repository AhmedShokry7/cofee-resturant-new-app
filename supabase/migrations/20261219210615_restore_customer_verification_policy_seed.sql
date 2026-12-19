-- Restore the required customer verification policy row if it was removed.
-- Keep the baseline aligned with later verification policy migrations.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

INSERT INTO core.customer_verification_policy(singleton, version, mode, policy)
VALUES (
  true,
  3,
  'email_first',
  '{
    "authentication": {
      "email_password_requires_verified_email": true,
      "email_otp_requires_verified_email": true,
      "approved_trusted_identity": [],
      "account_identity_requirement": "email_or_trusted"
    },
    "contact": {
      "fulfillment_requires_valid_contact_phone": true,
      "contact_phone_requires_verification": false
    },
    "services": {
      "online_payment": {
        "requires_authenticated_customer": true,
        "requires_verified_phone": false,
        "requires_valid_contact_phone": true
      },
      "reservation": {
        "requires_authenticated_customer": true,
        "requires_valid_contact_phone": true,
        "requires_verified_phone": false
      },
      "cash_on_delivery": {
        "requires_authenticated_customer": true,
        "requires_verified_phone": false,
        "requires_valid_contact_phone": true,
        "abuse_controls": [
          "server_rate_limit",
          "order_value_limit",
          "address_velocity_limit",
          "account_age_check"
        ]
      }
    },
    "sensitive_operations": {
      "require_recent_reauthentication": true,
      "reauthentication_max_age_seconds": 300
    },
    "phone_otp": {
      "available_only_when_provider_operational": true
    },
    "customer_phone_verification": {
      "required_for_customer_workflows": false
    },
    "demo": {
      "enabled": false,
      "authorized_customer_ids": []
    }
  }'::jsonb
)
ON CONFLICT (singleton) DO NOTHING;

COMMIT;
