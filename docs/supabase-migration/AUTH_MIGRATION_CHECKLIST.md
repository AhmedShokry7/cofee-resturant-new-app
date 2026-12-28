# Auth migration gate

- [x] Export supported `auth` tables within the consistent database archive; two user UUIDs, two nonempty password hashes and two linked identities were verified in the encrypted archive.
- [x] Preserve source data under the same database snapshot and verify source content fingerprint privately.
- [ ] Restore `auth` data with UUIDs, hashes, identities, confirmations, metadata, MFA records and application profile relationships intact in managed Zurich.
- [ ] Reconfigure providers, client IDs/secrets, SMTP, SMS, templates, Site URL, redirects, hooks, session settings and rate limits through a secure channel.
- [ ] Verify synthetic password, OAuth, MFA, email, phone, reset, staff and customer paths on an isolated destination.
- [ ] Confirm project signing-key/session behavior; prepare controlled re-login for existing clients if tokens cannot be safely continued.
- [ ] Verify both permitted and denied profile/role operations. Do not reset customer passwords for convenience.

State: **source capture verified; managed restoration and sign-in pending**. Retaining the password hashes and UUIDs is technically supported by the archive; whether hosted Auth accepts and uses them must be demonstrated with actual login. Existing access/refresh tokens may need reauthentication because the destination signing keys and domain differ. Never reset passwords merely to bypass a failed restore.
