import test from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { dispatch } from "./dispatch.mjs";

function database({ branchId, unitId, jobId, otherUnitIds = [] }) {
  const calls = [];
  const unit = {
    id: unitId,
    branch_id: branchId,
    environment: "simulation",
    is_active: true,
    counter: 1,
    previous_hash: "previous-hash",
  };
  const units = [
    unit,
    ...otherUnitIds.map((id) => ({
      id,
      branch_id: branchId,
      environment: "simulation",
      is_active: true,
      counter: 9,
      previous_hash: "other-unit-hash",
    })),
  ];
  const job = {
    id: jobId,
    branch_id: branchId,
    unit_id: unitId,
    state: "pending",
    attempts: 0,
    adjustment_id: null,
    signed_xml: "<Invoice/>",
    hash: "a".repeat(64),
    snapshot: { invoice_type: "simplified" },
    invoice_number: "TEST-1",
  };
  return {
    calls,
    async query(sql, args = []) {
      calls.push({ sql, args });
      if (/^\s*select \* from einvoice\.units/i.test(sql)) {
        const selected = units.find((candidate) =>
          candidate.branch_id === args[0] &&
          candidate.environment === args[1] &&
          (args[2] == null || candidate.id === args[2]),
        );
        return {
          rows: selected ? [selected] : [],
        };
      }
      if (/^\s*select j\./i.test(sql)) {
        assert.equal(args[1], unitId, "invoice jobs must stay on the assigned EGS");
        return { rows: [job] };
      }
      if (/update einvoice\.jobs set state=\$2,cleared_xml/i.test(sql)) {
        return { rows: [{ adjustment_id: null }] };
      }
      return { rows: [] };
    },
  };
}

test("dispatch is pinned to its assigned EGS when a branch has multiple units", async () => {
  const branchId = randomUUID();
  const assignedUnitId = randomUUID();
  const otherUnitId = randomUUID();
  const jobId = randomUUID();
  const db = database({
    branchId,
    unitId: assignedUnitId,
    jobId,
    otherUnitIds: [otherUnitId],
  });
  const client = {
    environment: "simulation",
    report: async () => ({
      httpStatus: 200,
      status: "REPORTED",
      errors: [],
      warnings: [],
    }),
  };

  const state = await dispatch(
    db,
    branchId,
    client,
    {},
    {},
    {},
    assignedUnitId,
  );

  assert.equal(state, "reported");
  const unitRead = db.calls.find((call) => /select \* from einvoice\.units/i.test(call.sql));
  assert.deepEqual(unitRead.args, [branchId, "simulation", assignedUnitId]);
  assert.notEqual(unitRead.args[2], otherUnitId);
});

test("dispatch refuses a unit that is not assigned to the requested branch and environment", async () => {
  const branchId = randomUUID();
  const unitId = randomUUID();
  const db = database({ branchId, unitId: randomUUID(), jobId: randomUUID() });
  const client = { environment: "simulation" };

  await assert.rejects(
    () => dispatch(db, branchId, client, {}, {}, {}, unitId),
    /unit_mismatch/,
  );
  assert.equal(db.calls.some((call) => /select j\./i.test(call.sql)), false);
});
