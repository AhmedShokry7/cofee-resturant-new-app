# Provider integrations and external dependencies

## Current implementation

The integrations UI catalogs channels and can save non-secret provider/account metadata. A saved entry in `awaiting_credentials` is not a connected account. There are currently no verified OAuth flows, server secret bindings, provider API adapters, webhooks, account discovery, or end-to-end delivery tests.

## Owner-supplied prerequisites

| Channel | External prerequisites |
|---|---|
| Email | Provider account, verified sender/domain, DNS records, API credential in server secret storage, unsubscribe handling, approved test recipient |
| WhatsApp | Business account, approved sender/number, provider application, approved templates, webhook URL, API credential and required platform review |
| Push | Existing Firebase project/configuration, APNs credentials where applicable, notification permission and test devices |
| SMS | Regional sender registration, provider account, permitted templates/content, webhook and API credential |
| Instagram/Facebook | Meta business/page/ad accounts as needed, app review/permissions, OAuth callback, webhook and credentials |
| TikTok | Developer/business account, API access approval, OAuth callback, publishing permissions and credentials |
| Google Ads | Ads account, developer token/access approval, OAuth application, billing setup and credentials |
| Other ad channels | Business/ad account, platform permissions, billing authorization, API approval and server-side credentials |

Exact scopes, callback URLs, sender IDs, and webhook endpoints depend on the final deployment and provider registration; none can be truthfully supplied from the current workspace configuration.

## Safety and launch gate

Do not put secrets in Flutter assets, client metadata, logs, or this document. Before enabling any delivery, implement server-side secret storage and adapters, verify consent/suppression checks at send time, test idempotency/retries/unsubscribe/webhooks, and require explicit approval for outbound campaign execution and ad spend.
