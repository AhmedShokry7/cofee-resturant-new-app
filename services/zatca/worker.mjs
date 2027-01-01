import pg from "pg";
import { setTimeout as sleep } from "node:timers/promises";
import { X509Certificate, createPrivateKey } from "node:crypto";
import {
  FatooraClient,
  certificateFromToken,
  readCertificate,
} from "@rawasi/zatca";
import { dispatch } from "./dispatch.mjs";
import { environmentKey, open } from "./vault.mjs";
import { isAuthorizedDatabaseUrl } from "./project.mjs";

async function main() {
  const {
    ZATCA_ENV: environment,
    ZATCA_BRANCH: branchId,
    ZATCA_UNIT_ID: unitId,
    ZATCA_PROJECT_REF: projectRef,
    ZATCA_DB_URL: url,
  } = process.env;
  if (
    environment !== "simulation" || !branchId || !unitId ||
    !isAuthorizedDatabaseUrl(projectRef, url)
  ) {
    throw Error();
  }
  const db = new pg.Client({
    connectionString: url,
    ssl: { rejectUnauthorized: true },
    connectionTimeoutMillis: 10000,
  });
  await db.connect();
  try {
    const result = await db.query(
      "select * from einvoice.worker_unit_context($1,$2,$3)",
      [unitId, branchId, environment],
    );
    const row = result.rows[0];
    if (!row?.credential_ciphertext) throw Error();
    const key = environmentKey(
      environment,
      Number(row.credential_key_version ?? 1),
    );
    const credentialsBundle = open(
      Buffer.concat([
        Buffer.from(row.credential_nonce, "base64"),
        Buffer.from(row.credential_tag, "base64"),
        Buffer.from(row.credential_ciphertext, "base64"),
      ]),
      key,
      `zatca:${unitId}:${environment}`,
    );
    const seller = {
      name: row.legal_name,
      vatNumber: row.vat_number,
      crNumber: row.commercial_registration_number,
      address: row.national_address,
    };
    const { credentials, privateKeyPem } = credentialsBundle;
    const certificate = readCertificate(certificateFromToken(credentials.token));
    const x509 = new X509Certificate(Buffer.from(certificate.base64, "base64"));
    if (
      !x509.checkPrivateKey(createPrivateKey(privateKeyPem)) ||
      certificate.vatNumber !== seller.vatNumber ||
      certificate.notAfter <= new Date()
    ) throw Error();
    const client = new FatooraClient(environment);
    let nextCheck = 0;
    for (;;) {
      if (Date.now() >= nextCheck) {
        const alerts = await db.query("select einvoice.worker_alert_count() as count");
        if (Number(alerts.rows[0].count)) console.error("ZATCA_ATTENTION", alerts.rows[0].count);
        if (certificate.notAfter.getTime() - Date.now() < 30 * 86400000) console.error("ZATCA_RENEW_CERTIFICATE");
        nextCheck = Date.now() + 60000;
      }
      const state = await dispatch(
        db,
        branchId,
        client,
        seller,
        { privateKeyPem, certificate },
        credentials,
        unitId,
      );
      if (state === "idle") await sleep(1000);
      else console.log("ZATCA", state);
    }
  } finally {
    await db.end();
  }
}

main().catch(() => {
  console.error("ZATCA worker stopped. Check protected configuration, database access and unit status.");
  process.exitCode = 1;
});
