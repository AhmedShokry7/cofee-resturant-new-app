import { createHash } from "node:crypto";
import { readFile, writeFile } from "node:fs/promises";
const base =
  "https://zatca.gov.sa/ar/E-Invoicing/SystemsDevelopers/Pages/E-Invoice-specifications.aspx";
async function get(url) {
  const res = await fetch(url, {
    redirect: "error",
    signal: AbortSignal.timeout(30000),
  });
  if (!res.ok) throw Error("Official publication unavailable");
  return Buffer.from(await res.arrayBuffer());
}
const page = (await get(base)).toString();
const refs = [...page.matchAll(/href=["']([^"']+\.(pdf|xlsx))["']/gi)]
  .map((m) => new URL(m[1], base))
  .filter(
    (url) =>
      url.origin === new URL(base).origin &&
      url.pathname.includes("/SystemsDevelopers/Documents/"),
  );
if (refs.length < 2) throw Error("Review publication page");
const current = {};
for (const ref of refs.sort()) {
  const bytes = await get(ref);
  if (!(
    bytes.toString("ascii", 0, 4) === "%PDF" ||
    bytes.toString("ascii", 0, 2) === "PK"
  ))
    throw Error("Unexpected official document");
  current[ref.pathname] = createHash("sha256").update(bytes).digest("hex");
}
const path = new URL("./standards.json", import.meta.url);
const snapshot = JSON.stringify(current, null, 2) + "\n";
if (process.argv[2] === "--baseline")
  await writeFile(path, snapshot, { flag: "wx" });
else if ((await readFile(path, "utf8")).replaceAll("\r\n", "\n") !== snapshot)
  throw Error("ZATCA publications changed. Review before release.");
console.log("Official files checked", refs.length);
