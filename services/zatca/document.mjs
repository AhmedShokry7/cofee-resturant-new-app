import {
  riyadhClock,
  zatcaTotals,
  sellerGaps,
  ZATCA_PAYMENT_MEANS,
} from "@rawasi/zatca";
function requireValue(ok) {
  if (!ok) throw new Error("invalid_document");
}
function money(n) {
  requireValue(["number", "string"].includes(typeof n));
  const value = String(n);
  const match = /^(\d{1,10})(?:\.(\d{1,2}))?$/.exec(value);
  requireValue(match);
  const cents = BigInt(match[1]) * 100n + BigInt((match[2] ?? "").padEnd(2, "0") || "0");
  requireValue(cents <= BigInt(Number.MAX_SAFE_INTEGER));
  return Number(cents);
}
function signedMoney(n) {
  requireValue(["number", "string"].includes(typeof n));
  const value = String(n);
  if (value.startsWith("-")) return -money(value.slice(1));
  return money(value);
}
function text(value) {
  requireValue(
    typeof value === "string" && value.trim() && !/[\x00-\x1f]/.test(value),
  );
  return value.trim();
}
function address(a) {
  requireValue(
    a?.country === "SA" &&
      /^\d{4}$/.test(a.buildingNumber) &&
      /^\d{4}$/.test(a.additionalNumber) &&
      /^\d{5}$/.test(a.postalCode),
  );
  for (const k of ["street", "district", "city"]) text(a[k]);
}
export function documentFor(row, seller, counter, previousHash) {
  const s = row.snapshot;
  requireValue(
    !s.test_only &&
      !sellerGaps(seller).length &&
      s.seller.legal_name === seller.name &&
      s.seller.vat_number === seller.vatNumber,
  );
  address(seller.address);
  requireValue(
    s.currency_code === "SAR" &&
      s.tax_registration_status === "registered" &&
      s.tax_treatment === "standard",
  );
  const type = s.invoice_type === "standard" ? "STANDARD" : "SIMPLIFIED";
  requireValue(["standard", "simplified"].includes(s.invoice_type));
  const buyer = type === "STANDARD" ? s.buyer : null;
  if (buyer) {
    text(buyer.name);
    address(buyer.address);
    requireValue(/^3\d{13}3$/.test(buyer.vatNumber));
  }
  requireValue(type !== "STANDARD" || buyer);
  const a = row.adjustment;
  const gross = money(a ? a.amount : s.grand_total),
    vat = money(a ? a.vat_amount : s.vat_amount);
  const net = gross - vat;
  requireValue(net > 0);
  let lines;
  let exemptions;
  if (a) {
    requireValue(
      a.currency_code === "SAR" &&
        ["credit_note", "debit_note"].includes(a.adjustment_type),
    );
    const adjustmentBreakdown = s.tax_breakdown?.breakdown;
    if (Array.isArray(adjustmentBreakdown) && adjustmentBreakdown.length) {
      const reasons = new Map();
      lines = adjustmentBreakdown.map((group) => {
        const category = text(group.category_code);
        const rate = Number(group.rate);
        requireValue(["S", "Z", "E", "O"].includes(category));
        requireValue(Number.isFinite(rate) && rate >= 0 && rate <= 100);
        requireValue(category === "S" ? rate > 0 : rate === 0);
        const lineNet = money(group.taxable_base);
        const lineVat = money(group.vat_amount);
        const lineGross = money(group.gross_total);
        if (category === "S") {
          requireValue(group.reason_code == null && group.reason_text == null);
        } else {
          requireValue(
            typeof group.reason_code === "string" &&
              typeof group.reason_text === "string",
          );
          const prior = reasons.get(category);
          requireValue(
            !prior ||
              (prior.code === group.reason_code &&
                prior.reason === group.reason_text),
          );
          reasons.set(category, {
            code: group.reason_code,
            reason: group.reason_text,
          });
          exemptions ??= {};
          exemptions[category] = {
            code: group.reason_code,
            reason: group.reason_text,
          };
        }
        return {
          name: text(a.reason),
          quantity: 1,
          net: lineNet,
          vatRate: rate,
          vatCategory: category,
        };
      });
      requireValue(
        adjustmentBreakdown.reduce(
          (sum, group) => sum + money(group.gross_total),
          0,
        ) === gross,
      );
    } else {
      requireValue(Number(s.tax_rate) > 0);
      lines = [{ name: text(a.reason), quantity: 1, net, vatRate: Number(s.tax_rate), vatCategory: "S" }];
    }
  } else if (Array.isArray(s.lines) && s.lines.every((line) => line.tax_snapshot)) {
    const breakdown = s.tax_breakdown;
    requireValue(breakdown && Array.isArray(breakdown.breakdown));
    const reasonByCategory = new Map();
    lines = s.lines.map((line) => {
      const tax = line.tax_snapshot;
      const category = text(tax.category_code);
      requireValue(["S", "Z", "E", "O"].includes(category));
      const rate = Number(tax.rate);
      requireValue(Number.isFinite(rate) && rate >= 0 && rate <= 100);
      requireValue(category === "S" ? rate > 0 : rate === 0);
      const reasonCode = tax.reason_code ?? null;
      const reasonText = tax.reason_text ?? null;
      if (category === "S") {
        requireValue(reasonCode === null && reasonText === null);
      } else {
        requireValue(typeof reasonCode === "string" && typeof reasonText === "string");
        const prior = reasonByCategory.get(category);
        requireValue(!prior || (prior.code === reasonCode && prior.reason === reasonText));
        reasonByCategory.set(category, { code: reasonCode, reason: reasonText });
      }
      const lineNet = money(tax.taxable_base);
      const lineVat = money(tax.vat_amount);
      const lineGross = money(tax.gross_total);
      requireValue(lineNet >= 0 && lineVat >= 0);
      if (s.tax_included === false) requireValue(lineNet + lineVat === lineGross);
      return {
        name: text(line.name_ar || line.name_en),
        quantity: line.quantity,
        net: lineNet,
        vatRate: rate,
        vatCategory: category,
      };
    });
    for (const group of breakdown.breakdown) {
      const category = text(group.category_code);
      const reason = group.reason_code ?? null;
      const matches = lines.filter((line) =>
        line.vatCategory === category && line.vatRate === Number(group.rate)
      );
      const lineNet = matches.reduce((sum, line) => sum + line.net, 0);
      const remainder = money(group.taxable_base) - lineNet;
      if (remainder < 0) throw new Error("invalid_document");
      if (remainder > 0) {
        const name = category === "S" ? "رسوم التوصيل / Delivery" :
          `رسوم / Charge ${category}`;
        lines.push({
          name,
          quantity: 1,
          net: remainder,
          vatRate: Number(group.rate),
          vatCategory: category,
        });
      }
      if (category !== "S") {
        const reasonText = group.reason_text;
        requireValue(typeof reason === "string" && typeof reasonText === "string");
        const lineReason = reasonByCategory.get(category);
        requireValue(
          !lineReason ||
            (lineReason.code === reason && lineReason.reason === reasonText),
        );
        const priorExemption = exemptions?.[category];
        requireValue(
          !priorExemption ||
            (priorExemption.code === reason && priorExemption.reason === reasonText),
        );
        exemptions ??= {};
        exemptions[category] = {
          code: reason,
          reason: reasonText,
        };
      }
    }
    const totals = zatcaTotals(lines);
    const groupedGross = breakdown.breakdown.reduce(
      (sum, group) => sum + money(group.gross_total),
      0,
    );
    requireValue(groupedGross === gross);
    requireValue(totals.net === money(s.taxable_base));
    requireValue(totals.vatTotal === money(s.vat_amount));
    requireValue(
      totals.grandTotal + signedMoney(s.rounding_amount ?? 0) ===
        money(s.grand_total),
    );
  } else {
    requireValue(Number(s.tax_rate) === 15);
    const subtotal = money(s.subtotal),
      fee = money(s.delivery_fee),
      discount = money(s.discount_total);
    requireValue(
      typeof s.tax_included === "boolean" &&
        net === money(s.taxable_base) &&
        subtotal >= discount &&
        subtotal - discount + fee === (s.tax_included ? gross : net) &&
        money(s.tax_total) === (s.tax_included ? 0 : vat),
    );
    const items = s.lines.map((l) => ({
      name: text(l.name_ar || l.name_en),
      quantity: l.quantity,
      weight: money(l.line_total),
    }));
    requireValue(
      items.length && items.reduce((n, l) => n + l.weight, 0) === subtotal,
    );
    if (fee) items.push({ name: "التوصيل", quantity: 1, weight: fee });
    // Allocate discount only to products, then distribute inclusive VAT by cumulative rounding.
    let sum = 0n,
      allocated = 0;
    const scale = BigInt(subtotal || 1);
    const divisor = scale * BigInt(subtotal - discount + fee);
    lines = items.map(({ name, quantity, weight }, i) => {
      requireValue(Number.isSafeInteger(quantity) && quantity > 0);
      sum +=
        BigInt(weight) *
        BigInt(i === s.lines.length ? subtotal || 1 : subtotal - discount);
      const target = Number(
        (sum * BigInt(net) * 2n + divisor) / (2n * divisor),
      );
      const part = target - allocated;
      allocated = target;
      return { name, quantity, net: part, vatRate: 15, vatCategory: "S" };
    });
  }
  const totals = zatcaTotals(lines);
  requireValue(
    totals.vatTotal === vat &&
      totals.grandTotal + signedMoney(s.rounding_amount ?? 0) === gross,
  );
  const clock = riyadhClock(new Date(a ? a.issued_at : s.issued_at));
  const provider = s.payments?.length === 1 ? s.payments[0].provider : null;
  return {
    kind: a ? a.adjustment_type.toUpperCase() : "INVOICE",
    type,
    number: text(a ? a.adjustment_number : row.invoice_number),
    uuid: row.id,
    counter,
    previousHash,
    issueDate: clock.date,
    issueTime: clock.time,
    currency: "SAR",
    seller,
    buyer,
    corrects: a
      ? { number: text(row.invoice_number), reason: text(a.reason) }
      : null,
    paymentMeans:
      provider === "cash"
        ? ZATCA_PAYMENT_MEANS.cash
        : provider === "moyasar"
          ? ZATCA_PAYMENT_MEANS.bankCard
          : ZATCA_PAYMENT_MEANS.notDefined,
    lines,
    exemptions,
    vatTotal: vat,
    grandTotal: gross,
  };
}
