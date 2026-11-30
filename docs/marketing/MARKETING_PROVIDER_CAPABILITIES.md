# Provider capability matrix

This matrix describes code present today, not assumptions based on provider marketing pages. No provider is represented as connected unless the database reports an actual connected state.

| Provider family | Listed in setup catalog | Implemented adapter capabilities | Current setup behavior | Live state |
|---|---:|---|---|---|
| Facebook Pages / Instagram | Yes | None yet | Metadata-only credential/approval checklist | Awaiting credentials |
| Meta Ads / conversions | Yes | None yet | Setup metadata only | Awaiting credentials/approval |
| TikTok / TikTok Ads / Events | Yes | None yet | Setup metadata only | Awaiting credentials/approval |
| Snapchat / Ads / Conversions | Yes | None yet | Setup metadata only | Awaiting credentials/approval |
| YouTube / X / LinkedIn | Yes | None yet | Setup metadata only | Awaiting credentials/approval |
| Google Business Profile / Google Ads / GA4 | Yes | None yet | Setup metadata only | Awaiting credentials/approval |
| WhatsApp Business | Yes | None yet | Setup metadata only | Awaiting business verification/template approval |
| Email / SMS | Yes | None yet | Setup metadata only | Awaiting sender/provider credentials |
| Firebase Push / In-App | Yes | Existing push delivery system is separate; no Marketing Cloud adapter yet | Setup metadata only | Not connected by this module |
| Firebase Analytics | Yes | None yet | Setup metadata only | Awaiting credentials |

Unsupported operations: OAuth, token exchange/refresh, account discovery, publishing, media upload, ads creation/management/spend, webhook verification, sync and live health checks. Connect/setup currently records `awaiting_credentials`; it does not simulate success.
