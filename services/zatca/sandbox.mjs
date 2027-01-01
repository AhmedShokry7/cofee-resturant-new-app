import {
  FatooraClient,
  SANDBOX_OTP,
  onboard,
  runSamples,
  sampleSeller,
} from "@rawasi/zatca";
import { randomUUID } from "node:crypto";

const seller = {
  name: "Coffee Sandbox",
  vatNumber: "310122393500003",
  crNumber: "1010010000",
  address: {
    street: "King Fahd Road",
    buildingNumber: "1234",
    additionalNumber: "5678",
    district: "Al Olaya",
    city: "Riyadh",
    postalCode: "12345",
    country: "SA",
  },
};
const client = new FatooraClient("sandbox", {
  fetch: async (url, init) => {
    const response = await fetch(url, { ...init, redirect: "error" });
    console.log(new URL(url).pathname, response.status);
    return response;
  },
});
function report(results) {
  for (const r of results) {
    console.log(
      r.kind,
      r.status,
      "errors",
      r.errors.map((e) => e.code),
      "warnings",
      r.warnings.map((e) => e.code),
    );
    if (!r.passed || r.errors.length) process.exitCode = 1;
  }
}
try {
  const unit = await onboard(client, {
    seller,
    otp: SANDBOX_OTP,
    now: new Date(),
    csr: {
      vatNumber: seller.vatNumber,
      organizationName: seller.name,
      organizationUnit: "Riyadh",
      commonName: "Coffee Test Unit",
      serialNumber: "1-Coffee|2-1.0|3-" + randomUUID(),
      invoiceType: "1100",
      location: "Riyadh",
      industry: "Food",
    },
  });
  if ("failed" in unit) {
    report(unit.failed);
    process.exitCode = 1;
  } else {
    report(unit.checks);
    await (
      await import("./integration.mjs")
    ).integration(
      client,
      sampleSeller("sandbox", seller, unit.certificate.vatNumber),
      unit,
    );
    report(
      await runSamples(
        sampleSeller("sandbox", seller, unit.certificate.vatNumber),
        unit,
        (kind, doc) =>
          kind.startsWith("STANDARD")
            ? client.clear(unit.production, doc)
            : client.report(unit.production, doc),
        new Date(),
      ),
    );
  }
} catch (e) {
  console.error(
    "Sandbox stopped",
    e.name,
    e.code,
    e.status,
    e.cause?.code,
    e.stack?.split("\n").find((l) => l.includes("integration.mjs")),
  );
  process.exitCode = 1;
}
