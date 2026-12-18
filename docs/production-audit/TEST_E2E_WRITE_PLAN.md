# Phase 3 — proposed TEST-only E2E writes

**Project guard:** `webzzasosevzymftgszn` only. Before each run, compare `.env` URL, Management API project ID and the local manifest. Stop if any differs. Use only the four new Phase 3 identities and a unique `phase3-e2e-<run>` marker. Never use pre-existing customer or staff accounts. No production endpoint, real payment capture, paid AI call or outbound customer email.

**Authorization and result:** the user approved this exact batch and owner login after the four TEST identities were created. Address, avatar, denied staff insert, product image and option pricing tests ran on TEST. All 9 newly enabled cases passed in their final runs. The first image-test attempts exposed obsolete test assumptions and left one active product; it was matched by ID, slug and creation date and deactivated. All four products created during the image/option attempts are now inactive; `admin_delete_product` is a soft delete, so their rows remain. A read-only follow-up found zero related Storage objects, image rows, option links and option price overrides. No pre-existing product was modified.

## First mutation batch for live integration

1. As Customer A and B, create one marked address each, check cross-customer rejection and default selection, then delete only those marked addresses. Run the two mutating address bridge tests. The anonymous denial case also invokes a denied write RPC.
2. As Customer A, upload one 1×1 PNG avatar to the private TEST bucket, read it through that session, verify anonymous denial, then remove only that object's path and clear only Customer A's avatar reference. Run the two profile photo tests.
3. As the Phase 3 owner staff, create one uniquely named TEST product in an existing TEST category. Add and replace two 1×1 PNG product images, switch primary image, then remove its image records and Storage paths and deactivate the product through the admin RPC. As Customer A, try the expected denied image write; verify no row was created. Run the admin image E2E tests. The image test now uses strict cleanup; the original failed attempt left a product that was separately deactivated by exact ID.
4. Create a separate uniquely named product for option pricing; attach one existing option group and set a temporary 7.5 price delta, verify effective price, clear the delta and detach. Deactivate the new product only after checking for dependencies. The option E2E test was revised to use an isolated run marker and strict cleanup before running.
5. For the remaining customer staff-insert denial test, invoke one expected-denied insert using Customer A and verify no staff record or role was created.

**Boundaries:** no migration ledger repair, schema DDL, order, payment, subscription, invite, notification, POS or financial record in this batch. A broader order/payment/UAT write run will have its own exact plan and approval after these checks. If TEST data unexpectedly references a created row, stop cleanup and retain the row for investigation. Do not delete pre-existing records. Keep before/after counts and UUIDs in ignored local evidence; report aggregate outcomes without credentials.

## Recovery

Use the manifest of created UUIDs and paths, verify ownership by the run marker, and remove children before parent product/address/avatar rows. Do not perform broad table deletes. If cleanup fails, list the exact residual test UUIDs in an ignored local file and report the count. Do not remove immutable audit or financial history. The four test identities remain available for later authorized UAT until cleanup is explicitly scheduled.
