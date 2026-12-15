# Phone sign-in SMS provider

The Flutter app uses Supabase Auth `signInWithOtp` and `verifyOTP`; OTP
generation and verification remain owned by Supabase. The `send-sms` Edge
Function only transports the signed hook's code to the selected provider. A durable webhook-ID claim migration prevents duplicate delivery on hook retry.

## 4Jawaly setup (prepared, not activated)

The Edge Function supports Infobip by default and explicit 4Jawaly or Taqnyat adapters. Provider selection is server-only; existing deployments without `SMS_PROVIDER` keep using Infobip. Taqnyat is locally implemented and mocked, but is not activated or live-delivery tested.
No credentials belong in Flutter, `.env.flutter.json`, migrations, or source
control.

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
`https://<project-ref>.supabase.co/functions/v1/send-sms` with that hook
secret, and deploy this function with JWT verification disabled at the Edge
gateway (the handler verifies Supabase's webhook signature itself).

The provider API key and secret are sent only as HTTP Basic credentials to
`https://api-sms.4jawaly.com/api/v1/account/area/sms/send`. Destinations are
normalized to international digits without `+`, matching the provider's API
format. The sender must be approved in 4Jawaly for Saudi network delivery.

## Before the first real SMS

1. Verify the 4Jawaly account and sender ID are approved for authentication
   messages; the dashboard was unverified when inspected.
2. Confirm there is message credit; the dashboard showed cash balance 0.00 and
   a text balance of 10 at that time.
3. Add the API key, API secret and approved sender through Supabase's secret
   manager. Never paste them into chat or the app build config.
4. Deploy the function and confirm the Send SMS hook is configured.
5. Make one explicit test OTP request to a number you control and check the
   delivery log. This is the step that sends/bills the first SMS.

Unit tests use a mocked HTTP client and do not send messages.

## Taqnyat setup (prepared, not activated)

Taqnyat transports the Supabase-generated OTP as custom message text. It does not generate or verify OTPs. Configure these names only after an owner-approved provider account and sender are operational:

```text
SMS_PROVIDER=taqnyat
TAQNYAT_API_TOKEN=<API token>
TAQNYAT_SENDER=<approved sender>
SEND_SMS_HOOK_SECRET=<existing Supabase Send SMS hook secret>
```

No provider values are stored in source control or the client. Local mocked tests cover the fixed API endpoint, bearer authorization, sender/body payload, invalid destinations, rejection responses, bounded timeouts, and duplicate signed-hook suppression. They do not send SMS.

The durable claim requires local migration `20261215140000_sms_hook_delivery_deduplication.sql`, service-role-only RPC execution, and `SUPABASE_URL` plus `SUPABASE_SERVICE_ROLE_KEY` in the Edge runtime. A claim is made before provider delivery, so uncertain delivery is not automatically retried; the customer must request a fresh code. Apply and deploy the migration/function together in an authorized environment. No hosted migration, hook change, secret change, or provider switch has been made.
