import pg from "pg";
import { isAuthorizedDatabaseUrl } from "./project.mjs";
import {
  activeKeyVersion,
  environmentKey,
} from "./vault.mjs";
import { rewrapCredential } from "./rotation.mjs";

function required(name) {
  const value = process.env[name];
  if (!value) throw Error(`missing_${name.toLowerCase()}`);
  return value;
}

async function main() {
  const environment = required("ZATCA_ENV");
  const unitId = required("ZATCA_UNIT_ID");
  const projectRef = required("ZATCA_PROJECT_REF");
  const url = required("ZATCA_DB_URL");
  if (
    environment !== "simulation" ||
    !/^[0-9a-f-]{36}$/i.test(unitId) ||
    !isAuthorizedDatabaseUrl(projectRef, url)
  ) throw Error("rotation_target_rejected");

  const targetVersion = activeKeyVersion(environment);
  const targetKey = environmentKey(environment, targetVersion);
  const db = new pg.Client({
    connectionString: url,
    ssl: { rejectUnauthorized: true },
    connectionTimeoutMillis: 10000,
  });
  await db.connect();
  try {
    const read = async () => {
      const result = await db.query(
        "select * from einvoice.worker_rotation_context($1,$2)",
        [unitId, environment],
      );
      return result.rows[0];
    };
    let row = await read();
    if (!row?.credential_ciphertext) throw Error("credentials_unavailable");
    const currentVersion = Number(row.credential_key_version ?? 1);
    if (currentVersion > targetVersion) throw Error("rotation_version_regressed");
    if (currentVersion === targetVersion) {
      rewrapCredential(row, {
        unitId,
        environment,
        currentKey: targetKey,
        targetKey,
        targetVersion,
      });
      console.log("ZATCA_KEY_ROTATION_ALREADY_CURRENT");
      return;
    }
    const currentKey = environmentKey(environment, currentVersion);
    const wrapped = rewrapCredential(row, {
      unitId,
      environment,
      currentKey,
      targetKey,
      targetVersion,
    });
    await db.query(
      "select einvoice.worker_rotate_credentials($1,$2,$3,$4,$5,$6)",
      [
        unitId,
        currentVersion,
        targetVersion,
        wrapped.credential_ciphertext,
        wrapped.credential_nonce,
        wrapped.credential_tag,
      ],
    );
    row = await read();
    if (Number(row?.credential_key_version) !== targetVersion) {
      throw Error("rotation_state_unverified");
    }
    rewrapCredential(row, {
      unitId,
      environment,
      currentKey: targetKey,
      targetKey,
      targetVersion,
    });
    console.log("ZATCA_KEY_ROTATION_VERIFIED");
  } finally {
    await db.end();
  }
}

if (import.meta.main) {
  main().catch((error) => {
    const message = error instanceof Error ? error.message : "rotation_failed";
    const safe = /^[a-z0-9_]{1,64}$/i.test(message)
      ? message
      : "rotation_failed";
    console.error(`ZATCA_KEY_ROTATION_FAILED:${safe}`);
    process.exitCode = 1;
  });
}

