export const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
export const HASH_RE = /^[0-9a-f]{64}$/;
export function isInvoiceId(value) {
  return typeof value === "string" && UUID_RE.test(value);
}
export function expectedObjectPath(invoiceId, snapshotHash) {
  if (!isInvoiceId(invoiceId) || !HASH_RE.test(snapshotHash)) {
    throw new Error("invalid_invoice_identity");
  }
  return `invoices/${invoiceId}/${snapshotHash}.pdf`;
}
export function validateInvoiceSnapshot(snapshot, invoiceType) {
  if (!snapshot || typeof snapshot !== "object" || !Array.isArray(snapshot.lines)) {
    throw new Error("invalid_invoice_snapshot");
  }
  const seller = snapshot.seller ?? {};
  const testInvoice = invoiceType === "test_simplified";
  if (testInvoice && (snapshot.test_only !== true || snapshot.test_qr_structure_only !== true || snapshot.document_watermark !== "TEST ONLY — NOT A TAX INVOICE" || !nonEmpty(seller.seller_label) || !nonEmpty(seller.address_label))) {
    throw new Error("invalid_test_invoice_snapshot");
  }
  if (!nonEmpty(seller.legal_name) && !nonEmpty(seller.name_ar) && !nonEmpty(seller.name_en) && !(testInvoice && nonEmpty(seller.seller_label))) {
    throw new Error("seller_identity_missing");
  }
  if (invoiceType !== "receipt" && !testInvoice && (!nonEmpty(seller.legal_name) || !nonEmpty(seller.vat_number))) {
    throw new Error("seller_tax_configuration_missing");
  }
  if (invoiceType !== "receipt" && !testInvoice && !/^[0-9]{15}$/.test(String(seller.vat_number ?? "").trim())) {
    throw new Error("seller_vat_number_invalid");
  }
  if (invoiceType !== "receipt" && !testInvoice && !nonEmpty(seller.address_ar) && !nonEmpty(seller.address_en) && !nonEmpty(seller.address)) {
    throw new Error("seller_address_missing");
  }
  if (!nonEmpty(snapshot.issued_at) || !nonEmpty(snapshot.currency_code)) {
    throw new Error("invoice_header_incomplete");
  }
  if (snapshot.lines.length === 0 || !snapshot.lines.every((line)=>nonEmpty(line.name_ar) || nonEmpty(line.name_en))) {
    throw new Error("invoice_line_name_missing");
  }
  if (invoiceType !== "receipt" && invoiceType !== "simplified" && invoiceType !== "test_simplified" && invoiceType !== "standard") {
    throw new Error("invalid_invoice_type");
  }
}
export function buildZatcaPhaseOneQrPayload(snapshot) {
  const seller = snapshot.seller ?? {};
  if (snapshot.test_only === true && snapshot.test_qr_structure_only === true) {
    const issuedAt = new Date(snapshot.issued_at);
    if (!Number.isFinite(issuedAt.getTime())) {
      throw new Error("invoice_header_incomplete");
    }
    return encodeTlv([
      [
        1,
        String(seller.seller_label ?? "TEST ONLY")
      ],
      [
        2,
        "TEST ONLY — NOT A LEGAL VAT NUMBER"
      ],
      [
        3,
        issuedAt.toISOString().replace(/\.\d{3}Z$/, "Z")
      ],
      [
        4,
        decimal(snapshot.grand_total)
      ],
      [
        5,
        decimal(snapshot.vat_amount)
      ]
    ]);
  }
  const issuedAt = new Date(snapshot.issued_at);
  if (!nonEmpty(seller.legal_name) || !/^[0-9]{15}$/.test(String(seller.vat_number ?? "").trim()) || !Number.isFinite(issuedAt.getTime())) {
    throw new Error("seller_tax_configuration_missing");
  }
  const timestamp = issuedAt.toISOString().replace(/\.\d{3}Z$/, "Z");
  const fields = [
    [
      1,
      seller.legal_name
    ],
    [
      2,
      seller.vat_number
    ],
    [
      3,
      timestamp
    ],
    [
      4,
      decimal(snapshot.grand_total)
    ],
    [
      5,
      decimal(snapshot.vat_amount)
    ]
  ];
  return encodeTlv(fields);
}
function encodeTlv(fields) {
  const bytes = [];
  for (const [tag, value] of fields){
    const encoded = new TextEncoder().encode(value.trim());
    if (encoded.length > 255) throw new Error(`zatca_qr_field_${tag}_too_long`);
    bytes.push(tag, encoded.length, ...encoded);
  }
  return btoa(String.fromCharCode(...bytes));
}
function decimal(value) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed < 0) {
    throw new Error("invalid_invoice_amount");
  }
  return parsed.toFixed(2);
}
function nonEmpty(value) {
  return typeof value === "string" && value.trim().length > 0;
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9pbnZvaWNlLWRvY3VtZW50cy9jb250cmFjdC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyJleHBvcnQgY29uc3QgVVVJRF9SRSA9XG4gIC9eWzAtOWEtZl17OH0tWzAtOWEtZl17NH0tWzEtOF1bMC05YS1mXXszfS1bODlhYl1bMC05YS1mXXszfS1bMC05YS1mXXsxMn0kL2k7XG5leHBvcnQgY29uc3QgSEFTSF9SRSA9IC9eWzAtOWEtZl17NjR9JC87XG5cbmV4cG9ydCBmdW5jdGlvbiBpc0ludm9pY2VJZCh2YWx1ZTogdW5rbm93bik6IHZhbHVlIGlzIHN0cmluZyB7XG4gIHJldHVybiB0eXBlb2YgdmFsdWUgPT09IFwic3RyaW5nXCIgJiYgVVVJRF9SRS50ZXN0KHZhbHVlKTtcbn1cblxuZXhwb3J0IGZ1bmN0aW9uIGV4cGVjdGVkT2JqZWN0UGF0aChcbiAgaW52b2ljZUlkOiBzdHJpbmcsXG4gIHNuYXBzaG90SGFzaDogc3RyaW5nLFxuKTogc3RyaW5nIHtcbiAgaWYgKCFpc0ludm9pY2VJZChpbnZvaWNlSWQpIHx8ICFIQVNIX1JFLnRlc3Qoc25hcHNob3RIYXNoKSkge1xuICAgIHRocm93IG5ldyBFcnJvcihcImludmFsaWRfaW52b2ljZV9pZGVudGl0eVwiKTtcbiAgfVxuICByZXR1cm4gYGludm9pY2VzLyR7aW52b2ljZUlkfS8ke3NuYXBzaG90SGFzaH0ucGRmYDtcbn1cblxuZXhwb3J0IGZ1bmN0aW9uIHZhbGlkYXRlSW52b2ljZVNuYXBzaG90KFxuICBzbmFwc2hvdDogUmVjb3JkPHN0cmluZywgYW55PixcbiAgaW52b2ljZVR5cGU6IHN0cmluZyxcbik6IHZvaWQge1xuICBpZiAoXG4gICAgIXNuYXBzaG90IHx8IHR5cGVvZiBzbmFwc2hvdCAhPT0gXCJvYmplY3RcIiB8fCAhQXJyYXkuaXNBcnJheShzbmFwc2hvdC5saW5lcylcbiAgKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwiaW52YWxpZF9pbnZvaWNlX3NuYXBzaG90XCIpO1xuICB9XG4gIGNvbnN0IHNlbGxlciA9IHNuYXBzaG90LnNlbGxlciA/PyB7fTtcbiAgY29uc3QgdGVzdEludm9pY2UgPSBpbnZvaWNlVHlwZSA9PT0gXCJ0ZXN0X3NpbXBsaWZpZWRcIjtcbiAgaWYgKFxuICAgIHRlc3RJbnZvaWNlICYmXG4gICAgKHNuYXBzaG90LnRlc3Rfb25seSAhPT0gdHJ1ZSB8fCBzbmFwc2hvdC50ZXN0X3FyX3N0cnVjdHVyZV9vbmx5ICE9PSB0cnVlIHx8XG4gICAgICBzbmFwc2hvdC5kb2N1bWVudF93YXRlcm1hcmsgIT09IFwiVEVTVCBPTkxZIOKAlCBOT1QgQSBUQVggSU5WT0lDRVwiIHx8XG4gICAgICAhbm9uRW1wdHkoc2VsbGVyLnNlbGxlcl9sYWJlbCkgfHwgIW5vbkVtcHR5KHNlbGxlci5hZGRyZXNzX2xhYmVsKSlcbiAgKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwiaW52YWxpZF90ZXN0X2ludm9pY2Vfc25hcHNob3RcIik7XG4gIH1cbiAgaWYgKFxuICAgICFub25FbXB0eShzZWxsZXIubGVnYWxfbmFtZSkgJiYgIW5vbkVtcHR5KHNlbGxlci5uYW1lX2FyKSAmJlxuICAgICFub25FbXB0eShzZWxsZXIubmFtZV9lbikgJiYgISh0ZXN0SW52b2ljZSAmJiBub25FbXB0eShzZWxsZXIuc2VsbGVyX2xhYmVsKSlcbiAgKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwic2VsbGVyX2lkZW50aXR5X21pc3NpbmdcIik7XG4gIH1cbiAgaWYgKFxuICAgIGludm9pY2VUeXBlICE9PSBcInJlY2VpcHRcIiAmJiAhdGVzdEludm9pY2UgJiZcbiAgICAoIW5vbkVtcHR5KHNlbGxlci5sZWdhbF9uYW1lKSB8fCAhbm9uRW1wdHkoc2VsbGVyLnZhdF9udW1iZXIpKVxuICApIHtcbiAgICB0aHJvdyBuZXcgRXJyb3IoXCJzZWxsZXJfdGF4X2NvbmZpZ3VyYXRpb25fbWlzc2luZ1wiKTtcbiAgfVxuICBpZiAoXG4gICAgaW52b2ljZVR5cGUgIT09IFwicmVjZWlwdFwiICYmICF0ZXN0SW52b2ljZSAmJlxuICAgICEvXlswLTldezE1fSQvLnRlc3QoU3RyaW5nKHNlbGxlci52YXRfbnVtYmVyID8/IFwiXCIpLnRyaW0oKSlcbiAgKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwic2VsbGVyX3ZhdF9udW1iZXJfaW52YWxpZFwiKTtcbiAgfVxuICBpZiAoXG4gICAgaW52b2ljZVR5cGUgIT09IFwicmVjZWlwdFwiICYmICF0ZXN0SW52b2ljZSAmJiAhbm9uRW1wdHkoc2VsbGVyLmFkZHJlc3NfYXIpICYmXG4gICAgIW5vbkVtcHR5KHNlbGxlci5hZGRyZXNzX2VuKSAmJiAhbm9uRW1wdHkoc2VsbGVyLmFkZHJlc3MpXG4gICkge1xuICAgIHRocm93IG5ldyBFcnJvcihcInNlbGxlcl9hZGRyZXNzX21pc3NpbmdcIik7XG4gIH1cbiAgaWYgKCFub25FbXB0eShzbmFwc2hvdC5pc3N1ZWRfYXQpIHx8ICFub25FbXB0eShzbmFwc2hvdC5jdXJyZW5jeV9jb2RlKSkge1xuICAgIHRocm93IG5ldyBFcnJvcihcImludm9pY2VfaGVhZGVyX2luY29tcGxldGVcIik7XG4gIH1cbiAgaWYgKFxuICAgIHNuYXBzaG90LmxpbmVzLmxlbmd0aCA9PT0gMCB8fFxuICAgICFzbmFwc2hvdC5saW5lcy5ldmVyeSgobGluZTogUmVjb3JkPHN0cmluZywgYW55PikgPT5cbiAgICAgIG5vbkVtcHR5KGxpbmUubmFtZV9hcikgfHwgbm9uRW1wdHkobGluZS5uYW1lX2VuKVxuICAgIClcbiAgKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwiaW52b2ljZV9saW5lX25hbWVfbWlzc2luZ1wiKTtcbiAgfVxuICBpZiAoXG4gICAgaW52b2ljZVR5cGUgIT09IFwicmVjZWlwdFwiICYmIGludm9pY2VUeXBlICE9PSBcInNpbXBsaWZpZWRcIiAmJlxuICAgIGludm9pY2VUeXBlICE9PSBcInRlc3Rfc2ltcGxpZmllZFwiICYmXG4gICAgaW52b2ljZVR5cGUgIT09IFwic3RhbmRhcmRcIlxuICApIHtcbiAgICB0aHJvdyBuZXcgRXJyb3IoXCJpbnZhbGlkX2ludm9pY2VfdHlwZVwiKTtcbiAgfVxufVxuXG5leHBvcnQgZnVuY3Rpb24gYnVpbGRaYXRjYVBoYXNlT25lUXJQYXlsb2FkKFxuICBzbmFwc2hvdDogUmVjb3JkPHN0cmluZywgYW55Pixcbik6IHN0cmluZyB7XG4gIGNvbnN0IHNlbGxlciA9IHNuYXBzaG90LnNlbGxlciA/PyB7fTtcbiAgaWYgKHNuYXBzaG90LnRlc3Rfb25seSA9PT0gdHJ1ZSAmJiBzbmFwc2hvdC50ZXN0X3FyX3N0cnVjdHVyZV9vbmx5ID09PSB0cnVlKSB7XG4gICAgY29uc3QgaXNzdWVkQXQgPSBuZXcgRGF0ZShzbmFwc2hvdC5pc3N1ZWRfYXQpO1xuICAgIGlmICghTnVtYmVyLmlzRmluaXRlKGlzc3VlZEF0LmdldFRpbWUoKSkpIHtcbiAgICAgIHRocm93IG5ldyBFcnJvcihcImludm9pY2VfaGVhZGVyX2luY29tcGxldGVcIik7XG4gICAgfVxuICAgIHJldHVybiBlbmNvZGVUbHYoW1xuICAgICAgWzEsIFN0cmluZyhzZWxsZXIuc2VsbGVyX2xhYmVsID8/IFwiVEVTVCBPTkxZXCIpXSxcbiAgICAgIFsyLCBcIlRFU1QgT05MWSDigJQgTk9UIEEgTEVHQUwgVkFUIE5VTUJFUlwiXSxcbiAgICAgIFszLCBpc3N1ZWRBdC50b0lTT1N0cmluZygpLnJlcGxhY2UoL1xcLlxcZHszfVokLywgXCJaXCIpXSxcbiAgICAgIFs0LCBkZWNpbWFsKHNuYXBzaG90LmdyYW5kX3RvdGFsKV0sXG4gICAgICBbNSwgZGVjaW1hbChzbmFwc2hvdC52YXRfYW1vdW50KV0sXG4gICAgXSk7XG4gIH1cbiAgY29uc3QgaXNzdWVkQXQgPSBuZXcgRGF0ZShzbmFwc2hvdC5pc3N1ZWRfYXQpO1xuICBpZiAoXG4gICAgIW5vbkVtcHR5KHNlbGxlci5sZWdhbF9uYW1lKSB8fFxuICAgICEvXlswLTldezE1fSQvLnRlc3QoU3RyaW5nKHNlbGxlci52YXRfbnVtYmVyID8/IFwiXCIpLnRyaW0oKSkgfHxcbiAgICAhTnVtYmVyLmlzRmluaXRlKGlzc3VlZEF0LmdldFRpbWUoKSlcbiAgKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwic2VsbGVyX3RheF9jb25maWd1cmF0aW9uX21pc3NpbmdcIik7XG4gIH1cbiAgY29uc3QgdGltZXN0YW1wID0gaXNzdWVkQXQudG9JU09TdHJpbmcoKS5yZXBsYWNlKC9cXC5cXGR7M31aJC8sIFwiWlwiKTtcbiAgY29uc3QgZmllbGRzOiBbbnVtYmVyLCBzdHJpbmddW10gPSBbXG4gICAgWzEsIHNlbGxlci5sZWdhbF9uYW1lXSxcbiAgICBbMiwgc2VsbGVyLnZhdF9udW1iZXJdLFxuICAgIFszLCB0aW1lc3RhbXBdLFxuICAgIFs0LCBkZWNpbWFsKHNuYXBzaG90LmdyYW5kX3RvdGFsKV0sXG4gICAgWzUsIGRlY2ltYWwoc25hcHNob3QudmF0X2Ftb3VudCldLFxuICBdO1xuICByZXR1cm4gZW5jb2RlVGx2KGZpZWxkcyk7XG59XG5cbmZ1bmN0aW9uIGVuY29kZVRsdihmaWVsZHM6IFtudW1iZXIsIHN0cmluZ11bXSk6IHN0cmluZyB7XG4gIGNvbnN0IGJ5dGVzOiBudW1iZXJbXSA9IFtdO1xuICBmb3IgKGNvbnN0IFt0YWcsIHZhbHVlXSBvZiBmaWVsZHMpIHtcbiAgICBjb25zdCBlbmNvZGVkID0gbmV3IFRleHRFbmNvZGVyKCkuZW5jb2RlKHZhbHVlLnRyaW0oKSk7XG4gICAgaWYgKGVuY29kZWQubGVuZ3RoID4gMjU1KSB0aHJvdyBuZXcgRXJyb3IoYHphdGNhX3FyX2ZpZWxkXyR7dGFnfV90b29fbG9uZ2ApO1xuICAgIGJ5dGVzLnB1c2godGFnLCBlbmNvZGVkLmxlbmd0aCwgLi4uZW5jb2RlZCk7XG4gIH1cbiAgcmV0dXJuIGJ0b2EoU3RyaW5nLmZyb21DaGFyQ29kZSguLi5ieXRlcykpO1xufVxuXG5mdW5jdGlvbiBkZWNpbWFsKHZhbHVlOiB1bmtub3duKTogc3RyaW5nIHtcbiAgY29uc3QgcGFyc2VkID0gTnVtYmVyKHZhbHVlKTtcbiAgaWYgKCFOdW1iZXIuaXNGaW5pdGUocGFyc2VkKSB8fCBwYXJzZWQgPCAwKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwiaW52YWxpZF9pbnZvaWNlX2Ftb3VudFwiKTtcbiAgfVxuICByZXR1cm4gcGFyc2VkLnRvRml4ZWQoMik7XG59XG5cbmZ1bmN0aW9uIG5vbkVtcHR5KHZhbHVlOiB1bmtub3duKTogYm9vbGVhbiB7XG4gIHJldHVybiB0eXBlb2YgdmFsdWUgPT09IFwic3RyaW5nXCIgJiYgdmFsdWUudHJpbSgpLmxlbmd0aCA+IDA7XG59XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsT0FBTyxNQUFNLFVBQ1gsNkVBQTZFO0FBQy9FLE9BQU8sTUFBTSxVQUFVLGlCQUFpQjtBQUV4QyxPQUFPLFNBQVMsWUFBWSxLQUFjO0VBQ3hDLE9BQU8sT0FBTyxVQUFVLFlBQVksUUFBUSxJQUFJLENBQUM7QUFDbkQ7QUFFQSxPQUFPLFNBQVMsbUJBQ2QsU0FBaUIsRUFDakIsWUFBb0I7RUFFcEIsSUFBSSxDQUFDLFlBQVksY0FBYyxDQUFDLFFBQVEsSUFBSSxDQUFDLGVBQWU7SUFDMUQsTUFBTSxJQUFJLE1BQU07RUFDbEI7RUFDQSxPQUFPLENBQUMsU0FBUyxFQUFFLFVBQVUsQ0FBQyxFQUFFLGFBQWEsSUFBSSxDQUFDO0FBQ3BEO0FBRUEsT0FBTyxTQUFTLHdCQUNkLFFBQTZCLEVBQzdCLFdBQW1CO0VBRW5CLElBQ0UsQ0FBQyxZQUFZLE9BQU8sYUFBYSxZQUFZLENBQUMsTUFBTSxPQUFPLENBQUMsU0FBUyxLQUFLLEdBQzFFO0lBQ0EsTUFBTSxJQUFJLE1BQU07RUFDbEI7RUFDQSxNQUFNLFNBQVMsU0FBUyxNQUFNLElBQUksQ0FBQztFQUNuQyxNQUFNLGNBQWMsZ0JBQWdCO0VBQ3BDLElBQ0UsZUFDQSxDQUFDLFNBQVMsU0FBUyxLQUFLLFFBQVEsU0FBUyxzQkFBc0IsS0FBSyxRQUNsRSxTQUFTLGtCQUFrQixLQUFLLG1DQUNoQyxDQUFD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
// denoCacheMetadata=15759376584135943982,15792059619762177666