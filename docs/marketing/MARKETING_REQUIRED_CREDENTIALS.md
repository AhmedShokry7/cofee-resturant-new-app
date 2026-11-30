# Required credentials and approvals

No private credentials were added to source or migration metadata.

| Channel | Expected owner-supplied items | Approval / verification |
|---|---|---|
| Meta Pages/Instagram and Ads | Meta app ID/secret, business/page/ad account selection, system user/token via secure server storage | Business verification, app review/permissions, account policy |
| TikTok / Ads | App credentials, business/ad account, advertiser identifiers | API scopes/app review and advertiser authorization |
| Snapchat / Ads | App credentials, organization/ad account | Marketing API access and advertiser authorization |
| Google Ads / GA4 / Business Profile | OAuth client, developer token where applicable, customer/property/location IDs | Developer-token access level, OAuth consent and business ownership |
| YouTube / X / LinkedIn | OAuth application and target channel/page IDs | Platform scopes, app review and publishing eligibility |
| WhatsApp Business | Business app credentials, phone-number ID, WABA ID | Business verification, sender registration, template approval |
| Email | Sending domain/provider credentials and verified sender | DNS SPF/DKIM/DMARC and provider account review |
| SMS | Provider API credentials and sender ID | Local carrier/provider sender approval |
| Firebase Push | Server-side Firebase service identity and project ID | Firebase project access; never expose service key in app |
| Analytics/conversion APIs | Provider tokens/pixel/property IDs and event mapping | Consent/legal basis and platform event permission |

Exact callback/webhook URLs, estimated provider costs, and project IDs require the deployed base URL and selected provider plans; they are not guessed here.
