# Provider setup guide

## Current product behavior
Open Marketing Workspace → Channels and Integrations → Integration Setup. Select a provider and save the business/account label. This writes non-secret metadata and marks the record `awaiting_credentials`. It does not claim a connection and does not invoke an external API.

## Owner checklist before enabling adapters
- Create/verify the platform developer and business accounts.
- Create the provider application and configure business ownership.
- Supply OAuth client ID/secret only to server-side secret storage after the callback implementation is reviewed.
- Register an HTTPS callback and webhook URL from the deployed project URL. The local workspace has no verified deployment URL, so copyable production URLs are not yet available.
- Request the minimum required permissions and complete provider review/verification.
- Configure sender identity, domain DNS, approved templates, and test recipient(s) for direct channels.
- Run test connection and account discovery after adapter deployment.

## State vocabulary
Not configured; implementation incomplete; awaiting credentials; awaiting platform approval; connected with limited permissions; connected and verified; temporarily unavailable. The current table includes several of these states; operational transitions await adapter implementation.

Do not paste private keys into Flutter, client-visible metadata, or this documentation. No real posts, messages, or paid ads are performed by the current implementation.
