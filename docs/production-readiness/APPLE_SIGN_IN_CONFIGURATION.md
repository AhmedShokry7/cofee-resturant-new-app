# Apple Sign-In local preparation

Apple Sign-In code is implemented locally, but this is not evidence that the
Apple provider is enabled or operational in Supabase. No Apple credentials or
hosted settings were changed.

## Local behavior

- iOS uses Apple's native Authorization Services sheet and exchanges the
  identity token with Supabase Auth using a fresh raw nonce. The SHA-256 digest
  is supplied to Apple and the raw nonce to Supabase for validation.
- Android and web use Supabase's Apple OAuth flow. Supabase Flutter's existing
  `detectSessionInUri` callback listener consumes the configured redirect and
  the repository resolves the signed-in Auth UUID to the existing customer
  profile.
- Apple relay addresses remain valid Auth email addresses. Contact phone stays
  a separate, unverified profile value and is never requested for social sign-in.
- Apple may return first and last name only during the first native
  authorization. Nonempty name parts fill `profiles.full_name` only when the
  existing customer field is empty. Later null/empty metadata never clears a
  customer's name, avatar, or contact information.
- Provider cancellation returns the auth flow to idle. Missing tokens,
  provider errors, and OAuth callbacks that do not complete have separate stable
  customer-facing failure states.

## External Apple Developer and Supabase setup

1. In Apple Developer, use the existing iOS bundle identifier
   `com.newcoffee.customer` and enable **Sign in with Apple** for that App ID.
   The local iOS entitlement already declares the `Default` capability.
2. For Android/web OAuth, register an Apple Services ID (the identifier is
   owner-selected), associate it with the App ID, and register the Supabase
   project's Auth callback URL shown by the project's Auth provider setup.
3. Create an Apple Sign-In key and retain its private `.p8` securely. Configure
   the provider in Supabase with the Services ID, Team ID, Key ID, and generated
   client secret. Supabase requires rotating the generated client secret every
   six months. Never place these values in Flutter config or source control.
4. Add `com.newcoffee.customer` to the Apple provider's accepted Client IDs for
   native iOS tokens. For OAuth, ensure the Services ID is the first client ID
   in Supabase's Apple provider configuration.
5. Add
   `com.newcoffee.customer://auth-callback` (or the owner-approved
   `APPLE_OAUTH_REDIRECT_URL`) to Supabase Auth's redirect allowlist. The iOS
   URL type and Android intent filter are prepared locally for this scheme.
6. Enable manual identity linking in Supabase Auth only if the owner elects to
   activate the account-linking feature. It is a separate provider setting.
7. Test first authorization, returning authorization, private relay email,
   cancellation, callback recovery after app resume, and account linking on a
   controlled test account before customer release.

Apple Developer membership, accepted legal agreements, provider credentials,
the Supabase dashboard configuration, and device acceptance are external
prerequisites. Keep the customer button's server error honest until those are
configured and accepted.
