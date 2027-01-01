import { buildCsr, generatePrivateKey, sellerGaps } from "@rawasi/zatca";

export function preflight(profile, environment) {
  const { seller, csr } = profile;
  const a = seller?.address;
  if (
    !["simulation", "production"].includes(environment) ||
    !seller ||
    !a ||
    !csr
  )
    throw Error("profile");
  const required = [
    seller.name,
    seller.vatNumber,
    seller.crNumber,
    a.street,
    a.district,
    a.city,
    a.buildingNumber,
    a.additionalNumber,
    a.postalCode,
    csr.organizationUnit,
    csr.commonName,
    csr.location,
    csr.industry,
    csr.serialNumber,
  ];
  if (
    required.some(
      (x) =>
        typeof x !== "string" ||
        !x.trim() ||
        x !== x.trim() ||
        /[\x00-\x1f]/.test(x),
    ) ||
    sellerGaps(seller).length ||
    a.country !== "SA" ||
    !/^\d{4}$/.test(a.buildingNumber) ||
    !/^\d{4}$/.test(a.additionalNumber) ||
    !/^\d{5}$/.test(a.postalCode) ||
    !/^1-[^|]+\|2-[^|]+\|3-[^|]+$/.test(csr.serialNumber) ||
    csr.invoiceType !== "1100"
  )
    throw Error("profile");
  const input = {
    ...csr,
    vatNumber: seller.vatNumber,
    organizationName: seller.name,
  };
  buildCsr({ ...input, environment }, generatePrivateKey());
  return { seller, csr: input };
}
