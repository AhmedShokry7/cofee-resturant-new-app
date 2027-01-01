import {
  FIRST_PREVIOUS_HASH,
  signDocument,
  submissionOf,
  qrFromXml,
  FatooraError,
} from "@rawasi/zatca";
import { documentFor } from "./document.mjs";

async function transaction(db, run) {
  await db.query("begin");
  try {
    const result = await run();
    await db.query("commit");
    return result;
  } catch (e) {
    await db.query("rollback");
    throw e;
  }
}
async function claim(db, branch, client, seller, keys, expectedUnitId = null) {
  return transaction(db, async () => {
    const one = async (sql, args) => (await db.query(sql, args)).rows[0];
  const unit = await one(
    `select * from einvoice.units
      where branch_id=$1 and environment=$2 and is_active
        and ($3::uuid is null or id=$3)
      for update`,
      [branch, client.environment, expectedUnitId],
    );
    if (!unit) throw new Error("unit_mismatch");
    const j = await one(
      `select j.*,i.snapshot,i.invoice_number,to_jsonb(a) as adjustment
    from einvoice.jobs j join orders.invoices i on i.id=j.invoice_id
    left join orders.invoice_adjustments a on a.id=j.adjustment_id
    where j.branch_id=$1 and j.unit_id=$2 and j.state in ('pending','sending') and j.due<=now()
    and (j.adjustment_id is null or exists (select 1 from einvoice.jobs p where p.id=j.invoice_id and p.state in ('reported','cleared')))
    order by j.seq limit 1 for update of j`,
      [branch, unit.id],
    );
    if (!j) return null;
    const standard = j.snapshot.invoice_type === "standard";
    if (!j.signed_xml) {
      const count = Number(unit.counter) + 1;
      let stamped;
      try {
        if (keys.certificate.notAfter <= new Date()) throw new Error("expired");
        const doc = documentFor(
          j,
          seller,
          count,
          unit.previous_hash ?? FIRST_PREVIOUS_HASH,
        );
        stamped = signDocument(doc, keys);
      } catch {
        await db.query(
          "update einvoice.jobs set state='review',response='{\"reason\":\"validation_or_signing\"}' where id=$1",
          [j.id],
        );
        return { state: "review" };
      }
      j.signed_xml = stamped.xml;
      j.hash = stamped.invoiceHash;
      await db.query(
        "update einvoice.units set counter=$2,previous_hash=$3 where id=$1",
        [unit.id, count, j.hash],
      );
      await db.query(
        "update einvoice.jobs set counter=$2,signed_xml=$3,hash=$4,qr=$5 where id=$1",
        [j.id, count, j.signed_xml, j.hash, standard ? null : stamped.qr],
      );
    }
    await db.query(
      "update einvoice.jobs set state='sending',attempts=attempts+1,due=now()+interval '2 minutes' where id=$1",
      [j.id],
    );
    return {
      id: j.id,
      standard,
      attempt: j.attempts + 1,
      submission: submissionOf(
        { xml: j.signed_xml, invoiceHash: j.hash },
        j.id,
      ),
    };
  });
}

export async function dispatch(
  db,
  branch,
  client,
  seller,
  keys,
  credentials,
  expectedUnitId = null,
) {
  if (client.environment === "production") {
    throw new Error("production_activation_blocked");
  }
  if (!['sandbox', 'simulation'].includes(client.environment)) {
    throw new Error("invalid_zatca_environment");
  }
  const job = await claim(db, branch, client, seller, keys, expectedUnitId);
  if (!job || job.state) return job?.state ?? "idle";
  const { standard, id, submission, attempt } = job;
  let result;
  try {
    result = standard
      ? await client.clear(credentials, submission)
      : await client.report(credentials, submission);
  } catch (e) {
    if (!(e instanceof FatooraError)) throw e;
    result = {
      httpStatus: e.httpStatus,
      status: "ERROR",
      errors: [],
      warnings: [],
    };
  }
  const { httpStatus, status, errors, warnings } = result;
  let state = "review",
    xml = null,
    qr = null;
  if (
    httpStatus === 0 ||
    httpStatus === 429 ||
    httpStatus === 408 ||
    httpStatus >= 500
  )
    state = attempt >= 30 ? "review" : "pending";
  else if (
    httpStatus === 400 ||
    ["NOT_CLEARED", "NOT_REPORTED", "REJECTED"].includes(status)
  )
    state = "rejected";
  else if ([200, 202].includes(httpStatus) && !errors.length) {
    if (!standard && status === "REPORTED") state = "reported";
    if (standard && status === "CLEARED" && result.clearedInvoice) {
      const decoded = Buffer.from(result.clearedInvoice, "base64").toString(
        "utf8",
      );
      if (
        decoded.includes("<cbc:UUID>" + id + "</cbc:UUID>") &&
        qrFromXml(decoded)
      ) {
        xml = decoded;
        qr = qrFromXml(xml);
        state = "cleared";
      }
    }
  }
  await transaction(db, async () => {
    const changed = await db.query(
      `update einvoice.jobs set state=$2,cleared_xml=$3,qr=coalesce($4,qr),
   response=$5,due=now()+make_interval(secs=>$6)
   where id=$1 and attempts=$7 and state='sending' returning adjustment_id`,
      [
        id,
        state,
        xml,
        qr,
        JSON.stringify({ httpStatus, status, errors, warnings }),
        Math.min(900, 5 * 2 ** attempt),
        attempt,
      ],
    );
    if (!changed.rows.length) throw new Error("lease_lost");
    if (
      !changed.rows[0].adjustment_id &&
      ["reported", "cleared", "rejected"].includes(state)
    )
      await db.query("update orders.invoices set zatca_status=$2 where id=$1", [
        id,
        state,
      ]);
    if (httpStatus >= 200 && httpStatus < 300)
      await db.query(
        "update einvoice.units set last_communication_at=now() where id=(select unit_id from einvoice.jobs where id=$1)",
        [id],
      );
  });
  return state;
}
