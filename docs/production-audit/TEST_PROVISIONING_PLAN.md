# Phase 3 — isolated TEST account execution

**Target:** Supabase project `webzzasosevzymftgszn`, the project in `.env` and `supabase/config.toml`. Management API returned HTTP 200 and read-only database queries succeeded. Before provisioning this shared TEST project had 12 Auth users, 4 staff records and one active owner. Four new accounts were subsequently created under the user's specific approval.

**Permission boundary and result:** The prior authorization covered read-only TEST access. The user subsequently approved exactly four TEST accounts. All four were created on the confirmed project. The local `.env.phase2.local` and `.env.phase2.manifest.local` are ignored by Git and contain the generated credentials and IDs. No existing account was changed.

## Proposed mutation set

1. Generate one unpredictable run marker and four strong random passwords locally. Save them only in the ignored `.env.phase2.local`; do not print or commit them. Emails use the marker plus `customer-a`, `customer-b`, `owner`, and `branch-manager` at the reserved `example.com` domain. No existing address is reused.
2. Use the server-side Supabase Auth Admin `createUser` endpoint with `email_confirm: true` for four new users. This avoids confirmation mail to a real recipient. The existing signup trigger creates a customer profile initially.
3. For the two staff users only, insert `identity.staff_members` records with `status='active'`, then `identity.staff_roles` assignments: `owner` with global scope and `branch_manager` scoped to the single active TEST branch. The existing `identity.remove_customer_profile_on_staff` trigger removed their temporary customer profiles. The service-role key did not have direct `INSERT` on `identity.staff_members`; the approved staff rows were completed through the Management API database-write scope after a nonmutating permission probe. Do not change any pre-existing user, role, staff or profile row.
4. Use only the public key for customer/admin sign-in and RLS tests. Keep the service-role key confined to the local provisioning/cleanup process; never embed it in Flutter, the Web bundle, logs or reports. Test writes in later E2E work need a separate exact test-data plan and approval.
5. Record the four created Auth UUIDs, staff UUIDs, role links and run marker in the ignored local manifest. If provisioning fails, delete only records listed in that manifest in reverse dependency order. Before final cleanup, check whether any of those IDs owns orders, payments, files or audit records; preserve immutable financial/audit history and disable the test identities if deletion is unsafe. Never delete a pre-existing row.

## Expected impact and checks

- Four Auth users and their initial profile trigger effects; two customer profiles retained, two staff profiles removed by the existing trigger; two staff records and two staff-role links. A read-only post-provision query verified exactly these four user/profile/staff/role shapes.
- No product, order, payment, invitation, notification or migration change in this step.
- After creation, verify anonymous, Customer A/B, owner and branch-manager sessions against RLS and admin route permissions. Compare before/after aggregate counts and verify the exact run marker.
- If any role assignment or population invariant fails, stop and roll back only these four identities. All 12 pre-existing Auth users remain untouched.

The official Supabase [Auth Admin createUser documentation](https://supabase.com/docs/reference/javascript/auth-admin-createuser) requires server-side handling of the service-role key and supports `email_confirm: true`. Supabase [user-management guidance](https://supabase.com/docs/guides/auth/managing-user-data) notes that Auth deletion may be blocked by owned Storage objects and that existing JWTs can remain valid until expiry; cleanup must account for both.
