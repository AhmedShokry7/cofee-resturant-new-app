import { PGlite } from "@electric-sql/pglite";
import { pgcrypto } from "@electric-sql/pglite/contrib/pgcrypto";
import { readFile } from "node:fs/promises";
import { randomBytes, randomUUID } from "node:crypto";
import assert from "node:assert/strict";
import test from "node:test";
import { keyFrom, open, seal } from "./vault.mjs";
import { rewrapCredential } from "./rotation.mjs";

test("workspace isolates simulation sales and preserves fiscal XML on safe retry", async () => {
  const db = new PGlite({ extensions: { pgcrypto } });
  try {
    await db.exec(await readFile(new URL("./fixture.sql", import.meta.url), "utf8"));
    await db.exec(
      await readFile(
        new URL(
          "../../supabase/migrations/20261231010000_zatca_management_workspace.sql",
          import.meta.url,
        ),
        "utf8",
      ),
    );
    await db.exec(
      await readFile(
        new URL(
          "../../supabase/migrations/20261231220000_zatca_pdfa_xml_delivery.sql",
          import.meta.url,
        ),
        "utf8",
      ),
    );
    await db.exec(
      await readFile(
        new URL(
          "../../supabase/migrations/20261231230000_zatca_versioned_wrapping_keys.sql",
          import.meta.url,
        ),
        "utf8",
      ),
    );
    await db.exec(
      await readFile(
        new URL(
          "../../supabase/migrations/20261231240000_zatca_mixed_credit_note_tax.sql",
          import.meta.url,
        ),
        "utf8",
      ),
    );
    const branch = randomUUID();
    const role = randomUUID();
    await db.query(
      `insert into core.branches(id,code,name_ar,name_en,is_active,legal_name,vat_number,address)
       values($1,'TST','اختبار','Test',true,'Synthetic Seller','310122393500003','Riyadh')`,
      [branch],
    );
    await db.query(
      "insert into core.brands(id,tax_registration_status,tax_rate) values($1,'registered',15)",
      [randomUUID()],
    );
    await db.query("insert into identity.roles(id,code) values($1,'owner')", [role]);
    await db.query(
      "insert into identity.staff_members(id,user_id,status) values($1,$2,'active')",
      [randomUUID(), branch],
    );
    const staff = (await db.query("select id from identity.staff_members")).rows[0].id;
    await db.query("insert into identity.staff_roles(staff_id,role_id) values($1,$2)", [staff, role]);
    await db.query("select set_config('test.uid',$1,false)", [branch]);
    const address = {
      country: "SA",
      street: "Test Road",
      district: "Test District",
      city: "Riyadh",
      buildingNumber: "1234",
      additionalNumber: "5678",
      postalCode: "12345",
    };
    await db.query(
      "select public.admin_zatca_save_branch_profile($1,'1010010000',$2::jsonb,'Coffee')",
      [branch, JSON.stringify(address)],
    );
    const profile = (await db.query("select address,national_address from core.branches where id=$1", [branch])).rows[0];
    assert.equal(profile.national_address.city, "Riyadh");
    assert.match(profile.address, /Test Road/);

    const unit = (await db.query(
      `select public.admin_zatca_register_unit($1,'simulation','Synthetic EGS',
       '1-coffee|2-model|3-synthetic','Riyadh','Coffee','1100') id`,
      [branch],
    )).rows[0].id;
    const certificateStatus = async () => {
      const dashboard = (await db.query(
        "select public.admin_zatca_workspace($1) result",
        [branch],
      )).rows[0].result;
      return dashboard.branches[0].units.find((candidate) => candidate.id === unit)
        .certificate_status;
    };
    assert.equal(await certificateStatus(), "missing");
    await db.query(
      "update einvoice.units set certificate_expires_at=now()+interval '31 days' where id=$1",
      [unit],
    );
    assert.equal(await certificateStatus(), "valid");
    await db.query(
      "update einvoice.units set certificate_expires_at=now()+interval '29 days' where id=$1",
      [unit],
    );
    assert.equal(await certificateStatus(), "expiring");
    await db.query(
      "update einvoice.units set certificate_expires_at=now()-interval '1 second' where id=$1",
      [unit],
    );
    assert.equal(await certificateStatus(), "expired");
    await db.query(
      "update einvoice.units set certificate_expires_at=null where id=$1",
      [unit],
    );
    const debitInvoice = randomUUID();
    const debitSnapshot = {
      seller: {
        legal_name: "Synthetic Seller",
        vat_number: "310122393500003",
        address_ar: "الرياض",
      },
      invoice_type: "simplified",
      issued_at: "2026-12-31T08:00:00Z",
      currency_code: "SAR",
      tax_registration_status: "registered",
      tax_treatment: "standard",
      tax_rate: 15,
      tax_included: true,
      subtotal: 115,
      discount_total: 0,
      delivery_fee: 0,
      taxable_base: 100,
      vat_amount: 15,
      grand_total: 115,
      lines: [{ name_ar: "قهوة", name_en: "Coffee", quantity: 1, line_total: 115 }],
      payments: [{ provider: "cash" }],
    };
    await db.query(
      "insert into orders.orders(id,user_id,branch_id,order_number,payment_status) values($1,$2,$2,'DEBIT-TEST','paid')",
      [debitInvoice, branch],
    );
    await db.query(
      `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
       values($1,$2,'DEBIT-BASE','simplified',true,$3::jsonb,$1)`,
      [debitInvoice, branch, JSON.stringify(debitSnapshot)],
    );
    await db.query(
      `insert into einvoice.jobs(id,branch_id,unit_id,invoice_id,issued_at)
       values($1,$2,$3,$1,now())`,
      [debitInvoice, branch, unit],
    );
    await db.query("delete from identity.staff_roles where staff_id=$1", [staff]);
    await assert.rejects(
      () => db.query(
        "select public.admin_zatca_authorize_onboarding($1,'simulation')",
        [unit],
      ),
      /owner_authorization_required/,
    );
    await db.query("insert into identity.staff_roles(staff_id,role_id) values($1,$2)", [staff, role]);
    const authorized = await db.query(
      "select public.admin_zatca_authorize_onboarding($1,'simulation') result",
      [unit],
    );
    assert.equal(authorized.rows[0].result.owner_authorized, true);
    await db.query("select set_config('request.jwt.claim.role','service_role',false)");
    await db.query(
      `select public.admin_zatca_finish_onboarding($1,'cipher','nonce','tag',
       now()+interval '90 days','passed','[]'::jsonb,'simulation')`,
      [unit],
    );
    await db.query("select set_config('request.jwt.claim.role','authenticated',false)");
    await db.query(
      "update einvoice.jobs set state='reported',signed_xml='<Invoice/>',qr='synthetic-qr' where id=$1",
      [debitInvoice],
    );
    await assert.rejects(
      () => db.query(
        "select public.admin_issue_debit_note($1,11.50,1.00,'Synthetic debit test')",
        [debitInvoice],
      ),
      /accountant_confirmed_supported_vat_amount_required/,
    );
    const debitNote = (await db.query(
      "select public.admin_issue_debit_note($1,11.50,1.50,'Synthetic price correction') result",
      [debitInvoice],
    )).rows[0].result;
    const debitJob = (await db.query(
      "select id from einvoice.jobs where adjustment_id=$1",
      [debitNote.id],
    )).rows[0].id;
    await assert.rejects(
      () => db.query(
        "select public.invoice_adjustment_document_access($1)",
        [debitNote.id],
      ),
      /invoice adjustment not found/,
    );
    await db.query(
      "update einvoice.jobs set state='reported',signed_xml='<DebitNote/>',qr='synthetic-note-qr' where id=$1",
      [debitJob],
    );
    const noteAccess = (await db.query(
      "select public.invoice_adjustment_document_access($1) result",
      [debitNote.id],
    )).rows[0].result;
    assert.equal(noteAccess.document_type, "debit_note");
    assert.equal(noteAccess.snapshot.original_invoice_number, "DEBIT-BASE");
    assert.equal(noteAccess.phase2_qr, "synthetic-note-qr");

    const mixedOrder = randomUUID();
    const mixedInvoice = randomUUID();
    const mixedRefund = randomUUID();
    const mixedSnapshot = {
      invoice_type: "simplified",
      tax_registration_status: "registered",
      tax_treatment: "standard",
      tax_rate: 15,
      currency_code: "SAR",
      taxable_base: 200,
      vat_amount: 15,
      grand_total: 215,
      tax_breakdown: {
        breakdown: [
          { category_code: "S", rate: 15, reason_code: null, reason_text: null, taxable_base: 100, vat_amount: 15, gross_total: 115 },
          { category_code: "Z", rate: 0, reason_code: "VATEX-SA-32", reason_text: "Export of goods", taxable_base: 100, vat_amount: 0, gross_total: 100 },
        ],
      },
    };
    await db.query(
      "insert into orders.orders(id,user_id,branch_id,order_number,payment_status) values($1,$2,$2,'MIXED-CREDIT','paid')",
      [mixedOrder, branch],
    );
    await db.query(
      `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
       values($1,$2,'MIXED-BASE','simplified',true,$3::jsonb,$4)`,
      [mixedInvoice, branch, JSON.stringify(mixedSnapshot), mixedOrder],
    );
    await db.query(
      "insert into einvoice.jobs(id,branch_id,unit_id,invoice_id,issued_at) values($1,$2,$3,$1,now()) on conflict(id) do nothing",
      [mixedInvoice, branch, unit],
    );
    await db.query(
      "update einvoice.jobs set state='reported',signed_xml='<Invoice/>',qr='mixed-qr' where id=$1",
      [mixedInvoice],
    );
    await db.query(
      "insert into payments.payment_refunds(id,order_id,status,confirmed_amount,currency_code) values($1,$2,'succeeded',22,'SAR')",
      [mixedRefund, mixedOrder],
    );
    await assert.rejects(
      () => db.query(
        "select public.admin_issue_refund_credit_note($1,1.54,'Mixed partial refund')",
        [mixedRefund],
      ),
      /accountant_confirmed_mixed_tax_adjustment_amount_required/,
    );
    const mixedCredit = (await db.query(
      "select public.admin_issue_refund_credit_note($1,1.53,'Mixed partial refund') result",
      [mixedRefund],
    )).rows[0].result;
    const mixedCreditSnapshot = (await db.query(
      "select snapshot from orders.invoice_adjustments where id=$1",
      [mixedCredit.id],
    )).rows[0].snapshot;
    assert.equal(mixedCreditSnapshot.tax_breakdown.vat_amount, 1.53);
    assert.equal(mixedCreditSnapshot.tax_breakdown.rounding_amount, 0.01);
    assert.equal(mixedCreditSnapshot.tax_breakdown.grand_total, 22);
    assert.equal(
      mixedCreditSnapshot.tax_breakdown.breakdown.reduce((sum, item) => sum + item.gross_total, 0),
      22,
    );
    assert.equal(mixedCreditSnapshot.rounding_amount, 0.01);
    assert.deepEqual(
      mixedCreditSnapshot.tax_breakdown.breakdown.map((item) => item.category_code),
      ["S", "Z"],
    );
    const mixedCreditJob = (await db.query(
      "select id from einvoice.jobs where adjustment_id=$1",
      [mixedCredit.id],
    )).rows[0].id;
    await db.query(
      "update einvoice.jobs set state='reported',signed_xml='<CreditNote/>',qr='mixed-credit-qr' where id=$1",
      [mixedCreditJob],
    );
    const mixedCreditAccess = (await db.query(
      "select public.invoice_adjustment_document_access($1) result",
      [mixedCredit.id],
    )).rows[0].result;
    assert.equal(mixedCreditAccess.snapshot.rounding_amount, 0.01);
    assert.deepEqual(
      mixedCreditAccess.snapshot.lines.map((line) => line.tax_snapshot.category_code),
      ["S", "Z"],
    );

    await db.query("select set_config('request.jwt.claim.role','service_role',false)");
    const documentClaim = (await db.query(
      "select public.claim_invoice_adjustment_document_generation($1) result",
      [debitNote.id],
    )).rows[0].result;
    assert.equal(documentClaim.status, "claimed");
    assert.match(documentClaim.object_path, /^adjustments\/[0-9a-f-]{36}\/[0-9a-f]{64}-pdfa3\.pdf$/);
    await db.query(
      "select public.complete_invoice_adjustment_document_generation($1,$2,$3,128)",
      [debitNote.id, documentClaim.object_path, "c".repeat(64)],
    );
    await db.query("select set_config('request.jwt.claim.role','authenticated',false)");
    assert.equal(
      (await db.query("select status from orders.invoice_adjustment_documents where adjustment_id=$1", [debitNote.id])).rows[0].status,
      "ready",
    );
    await assert.rejects(
      () => db.query(
        `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
         values($1,$2,'LIVE-1','simplified',false,'{}'::jsonb,$1)`,
        [randomUUID(), branch],
      ),
      /simulation_environment_rejects_live_fiscal_documents/,
    );
    const invoice = randomUUID();
    await db.query(
      `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
       values($1,$2,'TEST-1','simplified',true,'{}'::jsonb,$1)`,
      [invoice, branch],
    );
    const job = (await db.query("select id from einvoice.jobs where invoice_id=$1", [invoice])).rows[0].id;
    await db.query("update einvoice.units set counter=1,previous_hash='hash-1' where id=$1", [unit]);
    await db.query(
      `update einvoice.jobs set counter=1,signed_xml='<Invoice>fixed</Invoice>',hash='hash-1',
       qr='qr',state='review',attempts=30,response='{"httpStatus":503}'::jsonb where id=$1`,
      [job],
    );
    const archive = (await db.query("select public.admin_zatca_document($1,'signed') result", [job])).rows[0].result;
    assert.equal(archive.xml, "<Invoice>fixed</Invoice>");
    assert.equal((await db.query("select public.admin_zatca_retry($1)", [job])).rows[0].admin_zatca_retry, true);
    const retried = (await db.query("select state,attempts,signed_xml from einvoice.jobs where id=$1", [job])).rows[0];
    assert.equal(retried.state, "pending");
    assert.equal(retried.attempts, 0);
    assert.equal(retried.signed_xml, "<Invoice>fixed</Invoice>");
    await assert.rejects(
      () => db.query("update einvoice.jobs set signed_xml='<Invoice>changed</Invoice>' where id=$1", [job]),
      /issued_fiscal_document_content_is_immutable/,
    );
    const standardInvoice = randomUUID();
    await db.query(
      `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
       values($1,$2,'TEST-STANDARD','standard',true,'{}'::jsonb,$1)`,
      [standardInvoice, branch],
    );
    const standardJob = (await db.query(
      "select id from einvoice.jobs where invoice_id=$1",
      [standardInvoice],
    )).rows[0].id;
    await db.query("update einvoice.units set counter=2,previous_hash='hash-2' where id=$1", [unit]);
    await db.query(
      `update einvoice.jobs set counter=2,signed_xml='<Invoice>standard</Invoice>',
       hash='hash-2',state='sending',attempts=1 where id=$1`,
      [standardJob],
    );
    await db.query(
      `update einvoice.jobs set state='cleared',cleared_xml='<Invoice>cleared</Invoice>',
       qr='cleared-qr' where id=$1`,
      [standardJob],
    );
    assert.equal(
      (await db.query("select qr from einvoice.jobs where id=$1", [standardJob])).rows[0].qr,
      "cleared-qr",
    );
    await assert.rejects(
      () => db.query("update einvoice.jobs set qr='changed-qr' where id=$1", [standardJob]),
      /issued_fiscal_document_content_is_immutable/,
    );
    const dashboard = (await db.query("select public.admin_zatca_workspace($1) result", [branch])).rows[0].result;
    assert.equal(dashboard.branches[0].unit.environment, "simulation");
    assert.equal(dashboard.branches[0].invoice_counts.pending, 1);
    assert.ok(dashboard.branches[0].audit.length > 0);

    await assert.rejects(
      () => db.query(
        `select public.admin_zatca_register_unit($1,'production','Blocked production unit',
         '1-coffee|2-model|3-production','Riyadh','Coffee','1100')`,
        [branch],
      ),
      /production_activation_blocked/,
    );

    const secondUnit = (await db.query(
      `select public.admin_zatca_register_unit($1,'simulation','Second Synthetic EGS',
       '1-coffee|2-model|3-synthetic-2','Riyadh','Coffee','1100') id`,
      [branch],
    )).rows[0].id;
    await db.query("select set_config('request.jwt.claim.role','service_role',false)");
    await db.query(
      `select public.admin_zatca_finish_onboarding($1,'cipher-2','nonce-2','tag-2',
       now()+interval '90 days','passed','[]'::jsonb,'simulation')`,
      [secondUnit],
    );
    await db.query("select set_config('request.jwt.claim.role','authenticated',false)");
    await db.query(
      "select public.admin_zatca_bind_device($1,'POS-SECOND','Second register')",
      [secondUnit],
    );
    const routedInvoice = randomUUID();
    await db.exec("begin");
    await db.query(
      "insert into einvoice.sale_context(xid,branch_id,device_reference) values(txid_current(),$1,'POS-SECOND')",
      [branch],
    );
    await db.query(
      `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
       values($1,$2,'TEST-SECOND','simplified',true,'{}'::jsonb,$1)`,
      [routedInvoice, branch],
    );
    await db.query("delete from einvoice.sale_context where xid=txid_current()");
    await db.exec("commit");
    const routedJob = (await db.query(
      "select unit_id from einvoice.jobs where invoice_id=$1",
      [routedInvoice],
    )).rows[0];
    assert.equal(routedJob.unit_id, secondUnit);
    const unboundInvoice = randomUUID();
    await db.exec("begin");
    await db.query(
      `insert into einvoice.sale_context(xid,branch_id,device_reference)
       values(txid_current(),$1,'POS-UNBOUND')`,
      [branch],
    );
    await assert.rejects(
      () => db.query(
        `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
         values($1,$2,'TEST-UNBOUND','simplified',true,'{}'::jsonb,$1)`,
        [unboundInvoice, branch],
      ),
      /pos_device_not_assigned_to_active_egs_unit/,
    );
    await db.exec("rollback");
    const multiDashboard = (await db.query(
      "select public.admin_zatca_workspace($1) result",
      [branch],
    )).rows[0].result;
    assert.equal(multiDashboard.branches[0].units.length, 2);
    assert.equal(multiDashboard.branches[0].units.filter((item) => item.is_default).length, 1);

    await db.query("select public.admin_zatca_set_default_unit($1)", [secondUnit]);
    const defaultRoutedInvoice = randomUUID();
    await db.query(
      `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
       values($1,$2,'TEST-DEFAULT','simplified',true,'{}'::jsonb,$1)`,
      [defaultRoutedInvoice, branch],
    );
    assert.equal(
      (await db.query("select unit_id from einvoice.jobs where invoice_id=$1", [defaultRoutedInvoice])).rows[0].unit_id,
      secondUnit,
    );
    await db.query("update einvoice.units set is_default=false where branch_id=$1", [branch]);
    const ambiguousInvoice = randomUUID();
    await assert.rejects(
      () => db.query(
        `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
         values($1,$2,'TEST-AMBIGUOUS','simplified',true,'{}'::jsonb,$1)`,
        [ambiguousInvoice, branch],
      ),
      /egs_unit_selection_required_for_branch/,
    );
    await db.query("select public.admin_zatca_set_default_unit($1)", [unit]);
    await db.query(
      "select public.admin_zatca_mark_unit_revoked($1,'REVOKED IN FATOORA','Synthetic revocation test')",
      [secondUnit],
    );
    const postRevocation = (await db.query(
      "select id,is_active,is_default,onboarding_status from einvoice.units where branch_id=$1",
      [branch],
    )).rows;
    assert.equal(
      postRevocation.find((item) => item.id === secondUnit).onboarding_status,
      "revoked",
    );
    assert.equal(
      postRevocation.filter((item) => item.is_active && item.is_default).length,
      1,
    );

    await db.query("select set_config('test.uid',$1,false)", [randomUUID()]);
    const outOfScope = (await db.query(
      "select public.admin_zatca_workspace($1) result",
      [branch],
    )).rows[0].result;
    assert.deepEqual(outOfScope.branches, []);
    await db.query("select set_config('test.uid',$1,false)", [branch]);

    const otherBranch = randomUUID();
    const otherInvoice = randomUUID();
    await db.query(
      `insert into core.branches(id,code,name_ar,name_en,is_active,legal_name,vat_number,address)
       values($1,'OTHER','اختبار آخر','Other',true,'Other Seller','310122393500003','Jeddah')`,
      [otherBranch],
    );
    await db.query(
      `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id)
       values($1,$2,'OTHER-1','simplified',true,'{}'::jsonb,$1)`,
      [otherInvoice, otherBranch],
    );
    await db.query(
      `insert into orders.invoice_adjustments(id,invoice_id,adjustment_number,adjustment_type,currency_code,amount,vat_amount,reason)
       values($1,$2,'OTHER-CN-1','credit_note','SAR',1,0.13,'synthetic')`,
      [randomUUID(), otherInvoice],
    );

    await db.exec("create role zatca_test_worker login; grant zatca_worker to zatca_test_worker");
    await db.query(
      "select public.admin_zatca_bind_worker_login($1,'zatca_test_worker')",
      [unit],
    );
    const context = `zatca:${unit}:simulation`;
    const versionOneKey = keyFrom(randomBytes(32).toString("base64"));
    const versionTwoKey = keyFrom(randomBytes(32).toString("base64"));
    const privateCredentials = {
      privateKeyPem: "synthetic-private-key",
      credentials: { token: "synthetic-certificate-token" },
    };
    const originalEnvelope = seal(privateCredentials, versionOneKey, context);
    const originalFields = {
      nonce: originalEnvelope.subarray(0, 12).toString("base64"),
      tag: originalEnvelope.subarray(12, 28).toString("base64"),
      ciphertext: originalEnvelope.subarray(28).toString("base64"),
    };
    await db.query(
      `update einvoice.units set credential_ciphertext=$2,credential_nonce=$3,
       credential_tag=$4,credential_key_version=1 where id=$1`,
      [unit, originalFields.ciphertext, originalFields.nonce, originalFields.tag],
    );
    await db.exec("set session authorization zatca_test_worker");
    const workerContext = (await db.query(
      "select * from einvoice.worker_unit_context($1,$2,'simulation')",
      [unit, branch],
    )).rows;
    assert.equal(workerContext.length, 1);
    assert.equal(workerContext[0].legal_name, "Synthetic Seller");
    assert.equal(workerContext[0].credential_key_version, 1);
    const rotationContext = (await db.query(
      "select * from einvoice.worker_rotation_context($1,'simulation')",
      [unit],
    )).rows[0];
    const rotated = rewrapCredential(rotationContext, {
      unitId: unit,
      environment: "simulation",
      currentKey: versionOneKey,
      targetKey: versionTwoKey,
      targetVersion: 2,
    });
    const rotationResult = await db.query(
      "select einvoice.worker_rotate_credentials($1,1,2,$2,$3,$4) version",
      [
        unit,
        rotated.credential_ciphertext,
        rotated.credential_nonce,
        rotated.credential_tag,
      ],
    );
    assert.equal(rotationResult.rows[0].version, 2);
    const persisted = (await db.query(
      "select * from einvoice.worker_rotation_context($1,'simulation')",
      [unit],
    )).rows[0];
    assert.equal(persisted.credential_key_version, 2);
    assert.deepEqual(
      open(
        Buffer.concat([
          Buffer.from(persisted.credential_nonce, "base64"),
          Buffer.from(persisted.credential_tag, "base64"),
          Buffer.from(persisted.credential_ciphertext, "base64"),
        ]),
        versionTwoKey,
        context,
      ),
      privateCredentials,
    );
    assert.equal(
      (await db.query(
        "select einvoice.worker_rotate_credentials($1,1,2,$2,$3,$4) version",
        [
          unit,
          rotated.credential_ciphertext,
          rotated.credential_nonce,
          rotated.credential_tag,
        ],
      )).rows[0].version,
      2,
    );
    assert.equal(
      (await db.query(
        "select count(*) from einvoice.worker_rotation_context($1,'simulation')",
        [secondUnit],
      )).rows[0].count,
      0,
    );
    assert.equal((await db.query("select count(*) from einvoice.units")).rows[0].count, 1);
    assert.equal((await db.query("select count(*) from orders.invoice_adjustments")).rows[0].count, 2);
    assert.equal((await db.query(
      "select count(*) from einvoice.worker_unit_context($1,$2,'simulation')",
      [secondUnit, branch],
    )).rows[0].count, 0);
    assert.equal((await db.query("select einvoice.worker_alert_count() as count")).rows[0].count, 0);
  } finally {
    await db.close();
  }
});
