# Saudi SMS provider research

Research date: 2026-12-15. This is a local selection record, not a purchase or provider endorsement. Published prices can change; OTP retry volume and multipart SMS change actual spend.

## Recommendation

- **Commercial primary after eligibility and acceptance: Taqnyat.** It is a Saudi provider with an official REST API that accepts caller-supplied message text, supports delivery callbacks, publishes VAT-inclusive local prepaid packages, and has the lowest published 100k tier reviewed. It is compatible with Supabase-generated OTPs as a transport because Supabase remains responsible for generating and verifying the code. The provider requires an active sender name; its published service flow is for Saudi registered businesses and sender-name verification requests a CR or freelancer certificate and related documents. Owner has no CR, and a freelancer certificate has not been established. No account, sender, or trial was activated.
- **Alternative: 4Jawaly.** Its official site advertises a Saudi REST API, developer sandbox, OTP, delivery reports, Arabic/Unicode, local coverage, and VAT-inclusive rates. Its published pages conflict on the entry price (SAR 0.12 vs SAR 0.14) and on whether sender-name costs are included. The currently deployed/local adapter uses the older `api-sms.4jawaly.com` Basic-auth API, while the current public developer page documents a different Bearer-token endpoint. Keep it as an alternative only after vendor confirms account eligibility, the correct API version, sender rules, sandbox behavior, and a written quote.
- **Development trial while the owner has no CR: retain Infobip as the existing implementation.** Its official trial is restricted to verified destination numbers, so it can exercise the signed Hook and delivery transport for an owner-controlled test number only. That is not broad customer OTP acceptance. Current local code defaults to Infobip. No message was sent and no provider credentials were read.

Taqnyat is selected for the future commercial path; Infobip remains the existing development adapter until another provider is verified and explicitly approved. This separates development convenience from the commercial recommendation and avoids rebuilding Auth: the provider remains a server-side transport behind Supabase's signed Send SMS Hook.

## Comparison

| Provider | Saudi published price / trial | CR, sender, API and evidence notes | Assessment |
|---|---|---|---|
| Taqnyat | 5k SAR 529; 10k 920; 25k 2,185; 50k 4,025; 100k 6,325, VAT included. API docs state SAR 1 trial balance. | REST API accepts dynamic message body; sender required and verified. Account instructions request valid CR for commercial entity or a freelancer certificate for freelance sender registration. Sender-name registration SAR 230/year; prepaid credit expiry up to 365 days. API has account-balance endpoint and delivery callback. | Commercial primary candidate; sender/business eligibility blocks current trial until clarified. |
| 4Jawaly | Official Arabic homepage: 1k–4,999 at SAR .12/SMS; 5k–24,999 at .10; 25k–99,999 at .08, VAT included. The English SMS page says 14 halalas for starter. Advertises free developer Sandbox. | Public API accepts custom body; docs advertise delivery callbacks and Arabic. Commercial sender eligibility and sender fee are unclear/inconsistent across official pages. Local/hosted handler uses a legacy API endpoint not matching current homepage sample. | Practical alternative after API/version and eligibility confirmation; not switched. |
| Infobip | Public pay-as-you-go Saudi listing: USD .09395/message; VAT not stated. Trial sends only to verified recipient numbers. | Existing adapter and signed Hook integration are already in local and hosted source. Provider account status, secret names/values, remaining balance and sender configuration cannot be queried with the available connector. | Keep for restricted development transport; not price-competitive for KSA commercial OTP at the published rate. |
| Msegat | Official FAQ offers 10 free SMS. Published price quote not found in the reviewed official pages. Balance valid one year. | Official FAQ says subscription requires a valid Saudi CR (at least two months remaining); no individual subscription. | Not suitable for the current no-CR trial need. |
| OurSMS | Official current page lists 1k SAR 130; 5k 500; 10k 900; 50k 3,700; 100k 6,900, VAT included. | Official public pricing page says package and amount drive price; minimum purchase/balance expiry and sender registration terms require confirmation. No direct documented Supabase-generated OTP acceptance reviewed. | Price reference; not selected. |
| Twilio | Official KSA page: USD .1949 per outbound segment, plus possible carrier/failed-processing fees; tax not stated. | Requires registered alphanumeric sender ID; Twilio states it cannot register domestic sender IDs for KSA-based brands. | Not selected: high published cost and domestic sender-registration constraint. |
| Authentica | Official pricing page: 2k credits SAR 240, 5k SAR 500, 20k SAR 1,600, 50k SAR 3,500; all VAT included; advertises 100 free verification credits. | Its OTP API generates and verifies its own codes (`send-otp`/`verify-otp`), not a documented pass-through transport for Supabase-generated codes. That would violate the required identity authority unless it offers a compatible raw SMS transport endpoint. | Not selected for Supabase Auth Hook without a compatible transport API. |

Prices above are provider-published, not quotations. There is no verified recharge minimum for Infobip, Msegat, or 4Jawaly in this review. An advertised free Sandbox is not equivalent to a real Supabase OTP accepted by a live carrier.

## Cost estimates

Costs below use one SMS segment per auth code and exclude retries, failed/uncertain delivery, provider taxes not stated, and annual sender fees. Taqnyat and 4Jawaly package costs are cash outlay for the smallest published package covering that volume. For 100 messages, the table also shows the allocated cost at the 1k/5k package unit price; the full pack must still be purchased. The 4Jawaly 100k tier is quote-only on its official page. Its 8-halalah figure is only an arithmetic estimate, not a confirmed offer.

| Monthly messages | Taqnyat unit-rate allocation | Taqnyat minimum published purchase | 4Jawaly published/derived usage | 4Jawaly minimum purchase / status |
|---:|---:|---:|---:|---|
| 100 | SAR 10.58 at 0.1058 | SAR 529 / 5k pack | SAR 12 at .12 | SAR 120 / 1k pack |
| 1,000 | SAR 105.80 at .1058 | SAR 529 / 5k pack | SAR 120 at .12 | SAR 120 / 1k pack |
| 5,000 | SAR 529 | SAR 529 | SAR 500 at .10 | SAR 500 |
| 10,000 | SAR 920 at .092 | SAR 920 | SAR 1,000 at .10 | SAR 1,000 |
| 25,000 | SAR 2,185 at .0874 | SAR 2,185 | SAR 2,000 at .08 | SAR 2,000 |
| 50,000 | SAR 4,025 at .0805 | SAR 4,025 | SAR 4,000 at .08 | SAR 4,000 |
| 100,000 | SAR 6,325 at .06325 | SAR 6,325 | SAR 8,000 at .08, unverified arithmetic only | Quote required |

For reference, at Infobip's published USD .09395, the estimated transport-only amounts are USD 9.40, 93.95, 469.75, 939.50, 2,348.75, 4,697.50, and 9,395 for those same volumes. Tax and account-specific carrier treatment are not stated on its public pricing page.

## Existing integration inventory

- Repository has `supabase/functions/send-sms`, a Standard Webhooks signed-request verifier, an Infobip adapter, and a 4Jawaly adapter. Function-level JWT verification is disabled because the Handler verifies the Supabase hook signature itself.
- The current local provider selector defaults to Infobip. Taqnyat and 4Jawaly are explicit server environment choices; no client-side provider switch exists.
- Read-only connected Supabase inventory on 2026-12-15: project `webzzasosevzymftgszn` is `ACTIVE_HEALTHY`; hosted `send-sms` is active version 22 with `verify_jwt=false`. The available connector could not enumerate Auth provider settings, Hook secret names, SMS secret names, balance, sender approval, OTP expiry, rate limits, CAPTCHA, or provider delivery logs. Secret values were not requested or exposed.
- The hosted migration ledger did not contain local AUTH-01, AUTH-04, or SMS idempotency migrations. No hosted schema/function/config mutation was made.
- Current `supabase/config.toml` identifies the Send SMS endpoint as signature-verified and keeps gateway JWT verification off. Hook remains Supabase Auth's only OTP authority.

## Trial and CR answers supported by evidence

- **Taqnyat:** its official API docs advertise SAR 1 startup balance, but also require an active sender name. Its SMS service form targets registered Saudi businesses; portal instructions request CR for commercial entities or a freelancer certificate for freelancers, and sender-name registration is SAR 230/year. Therefore free credit does not establish an owner-eligible, send-capable trial without a qualifying sender. A direct vendor confirmation is still needed on testing without either certificate.
- **4Jawaly:** advertises a free Sandbox and free API signup. The reviewed page did not establish whether the Sandbox can send dynamic, Supabase-generated OTP content to real Saudi phones, whether a sender is provided, or whether an individual without CR can activate a real sender.
- **Infobip:** official documentation permits testing messages to verified phone numbers on trial. This supports a controlled transport test but does not verify broad Saudi network coverage, sender identity or unrestricted production OTP.
- **Msegat:** CR required to subscribe, despite a 10-message trial offer.
- **Upgrade/migration:** no vendor guarantee was found for upgrading a personal trial to commercial status. Integration is provider-independent, so replacing the token, sender and server selector does not require an Auth redesign. Confirm account conversion with selected vendor before purchase.

## Configuration and activation status

Local Taqnyat adapter is implemented and mocked tests pass. It requires server-side `SMS_PROVIDER=taqnyat`, `TAQNYAT_API_TOKEN`, and an approved `TAQNYAT_SENDER`; `SEND_SMS_HOOK_SECRET` remains the Auth hook signing secret. Supabase's standard `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are used only by the local durable delivery-claim RPC path. No values are recorded here. Do not set these secrets or switch hosted provider until explicit deployment authorization.

The implementation sends the Supabase-generated code as message text over Taqnyat's custom-body REST API; it does not call the provider's OTP-generation service. Auth remains responsible for code generation, expiry and verification. Arabic and English templates are selected only from a whitelisted saved locale and contain no marketing text. Provider requests have bounded timeouts and are not retried. Durable webhook-ID claims prevent a repeated signed hook from creating duplicate sends; a delivery-uncertain timeout requires the user to request a new code rather than automatically replaying the same request.

## Owner actions when eligible

1. Confirm whether the owner has a Saudi freelancer certificate or other recognized business document acceptable to Taqnyat. Do not create or claim one if absent.
2. Ask the selected provider for written answers on personal/no-CR trial, real sender eligibility, dynamic OTP template approval, pricing/expiry, delivery receipts, API version and sender fee.
3. Complete free trial registration using the owner's account only after any required identity/legal acceptance is reviewed by the owner. Do not purchase credit or submit business documents here.
4. Before a controlled real OTP test, approve provider, sender, recipient, exact cost, time, hosted hook configuration, and rollback window.
