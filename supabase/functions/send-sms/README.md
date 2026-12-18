# Phone sign-in SMS provider

The Flutter app uses Supabase Auth `signInWithOtp` and `verifyOTP`; OTP
generation and verification remain owned by Supabase. The `send-sms` Edge
Function only transports the signed hook's code to the selected provider. The
reservation RPC atomically checks emergency suspension, claims the webhook,
applies resend/rate/usage limits, and persists the outcome before provider
submission.

## 4Jawaly setup (prepared, not activated)

The Edge Function supports Infobip by default and explicit 4Jawaly or Taqnyat
adapters. Provider selection is server-only; existing deployments without
`SMS_PROVIDER` keep using Infobip. Taqnyat is locally implemented and mocked,
but is not activated or live-delivery tested. No credentials belong in Flutter,
`.env.flutter.json`, migrations, or source control.

When the account credentials and approved sender are ready, set these as
Supabase Edge Function secrets:

```text
SMS_PROVIDER=4jawaly
FOURJAWALY_API_KEY=<API key>
FOURJAWALY_API_SECRET=<API secret>
FOURJAWALY_SENDER=<approved sender ID>
SEND_SMS_HOOK_SECRET=<existing Supabase Send SMS hook secret>
```

Then configure Supabase Auth → Hooks → Send SMS to call
`https://<project-ref>.supabase.co/functions/v1/send-sms` with that hook secret,
and deploy this function with JWT verification disabled at the Edge gateway (the
handler verifies Supabase's webhook signature itself).

The provider API key and secret are sent only as HTTP Basic credentials to
`https://api-sms.4jawaly.com/api/v1/account/area/sms/send`. Destinations are
normalized to international digits without `+`, matching the provider's API
format. The sender must be approved in 4Jawaly for Saudi network delivery.

## Before the first real SMS

1. Verify the 4Jawaly account and sender ID are approved for authentication
   messages; the dashboard was unverified when inspected.
2. Confirm there is message credit; the dashboard showed cash balance 0.00 and a
   text balance of 10 at that time.
3. Add the API key, API secret and approved sender through Supabase's secret
   manager. Never paste them into chat or the app build config.
4. Deploy the function and confirm the Send SMS hook is configured.
5. Make one explicit test OTP request to a number you control and check the
   delivery log. This is the step that sends/bills the first SMS.

Unit tests use a mocked HTTP client and do not send messages.

## Taqnyat setup (prepared, not activated)

Taqnyat transports the Supabase-generated OTP as custom message text. It does
not generate or verify OTPs. Configure these names only after an owner-approved
provider account and sender are operational:

```text
SMS_PROVIDER=taqnyat
TAQNYAT_API_TOKEN=<API token>
TAQNYAT_SENDER=<approved sender>
SEND_SMS_HOOK_SECRET=<existing Supabase Send SMS hook secret>
```

No provider values are stored in source control or the client. Local mocked
tests cover the fixed API endpoint, bearer authorization, sender/body payload,
invalid destinations, rejection responses, bounded timeouts, and duplicate
signed-hook suppression. They do not send SMS.

The local reservation gate requires migrations
`20261215140000_sms_hook_delivery_deduplication.sql` and
`20261216100000_sms_operational_controls.sql`, service-role-only hook RPC
execution, and the control/hash secrets above in the Edge runtime. A claim and
budget reservation happen before provider delivery, so uncertain delivery is not
automatically retried; the customer must request a fresh code. Apply and deploy
the migration, Edge Function and Admin app together in an authorized
environment. No hosted migration, hook change, secret change, or provider switch
has been made.

## Local operational controls (not deployed)

The signed hook requires `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, and
`SMS_BUDGET_HASH_SECRET` (32+ characters) to call the service-only reservation
and outcome RPCs. If either database call fails, the handler refuses to submit
SMS. Phone and Auth account identifiers are HMAC hashed before reservation.

The server applies a 30 second per-phone resend cooldown, hourly limits of 5 per
phone and 8 per Auth account, and a configurable global daily provider-request
cap (default 100). A trusted IP hash is supported by the reservation contract,
but the Supabase Send SMS Hook exposes only `user` and `sms`; the handler does
not trust forwarded client headers, so it does not claim IP enforcement. The
daily request cap limits provider requests; it is not a currency spend cap.
Provider cost is not inferred from request count. Admin status can read the
Taqnyat account balance when its account token is configured; unsupported
provider balances remain unavailable.

The Admin Identity page calls `admin_sms_operational_status`,
`admin_set_sms_suspension`, and `admin_set_sms_daily_request_limit`. The server
requires `settings.write`, validates limits/reasons, and audits suspension,
resume, and limit changes. Provider configuration is observed from the signed
Edge runtime on a request. The Admin refresh function can query Taqnyat's
read-only account balance endpoint; Infobip and 4Jawaly remain unknown where a
supported account-status endpoint is not configured. Provider availability,
carrier delivery and unsupported balances remain `unknown`/`unavailable`.
`submitted` means the provider accepted a request, not that the carrier
delivered it. `uncertain` requests are never retried automatically.

The rollback guard at
`supabase/rollback/20261216100000_sms_operational_controls.sql` intentionally
fails. Never restore a pre-gate `send-sms` function while the Auth hook or
provider credentials are active. If the gate-capable function cannot be repaired
forward, disable the Auth hook and revoke provider credentials first, verify
that submissions are impossible, and preserve claims/budgets/audit rows.
Rollback containment is exercised by the local replay harness.
