# Phone sign-in SMS provider

The Flutter app uses Supabase Auth `signInWithOtp` and `verifyOTP`; OTP
generation and verification remain owned by Supabase. The `send-sms` Edge
Function only transports the signed hook's code to the selected provider.

## 4Jawaly setup (prepared, not activated)

The Edge Function supports the documented 4Jawaly JSON API. Provider selection
is opt-in; existing deployments without `SMS_PROVIDER` keep using Infobip.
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
