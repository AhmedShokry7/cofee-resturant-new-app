import test from "node:test";
import assert from "node:assert/strict";
import { AUTHORIZED_PROJECT_REF, isAuthorizedDatabaseUrl } from "./project.mjs";

test("private ZATCA worker accepts only the verified project's direct database URL", () => {
  const ref = AUTHORIZED_PROJECT_REF;
  assert.equal(
    isAuthorizedDatabaseUrl(
      ref,
      `postgresql://zatca_worker:synthetic-password@db.${ref}.supabase.co:5432/postgres`,
    ),
    true,
  );
  for (const [candidateRef, value] of [
    [ref, "postgresql://zatca_worker:synthetic-password@db.ldnjeyytwenxrteggjry.supabase.co:5432/postgres"],
    ["ldnjeyytwenxrteggjry", `postgresql://zatca_worker:synthetic-password@db.${ref}.supabase.co:5432/postgres`],
    [ref, `postgresql://zatca_worker:synthetic-password@db.${ref}.supabase.co:5432/postgres?sslmode=disable`],
    [ref, `postgresql://zatca_worker:synthetic-password@db.${ref}.supabase.co:6543/postgres`],
    [ref, `postgresql://zatca_worker:synthetic-password@db.${ref}.supabase.co:5432/other`],
    [ref, `http://zatca_worker:synthetic-password@db.${ref}.supabase.co:5432/postgres`],
  ]) {
    assert.equal(isAuthorizedDatabaseUrl(candidateRef, value), false);
  }
});
