import { buildZatcaPhaseOneQrPayload, expectedObjectPath, isInvoiceId, validateInvoiceSnapshot } from "./contract.ts";
function assertEquals(actual, expected) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
  }
}
function assertThrows(action, message) {
  try {
    action();
  } catch (error) {
    if (error instanceof Error && error.message.includes(message)) return;
    throw error;
  }
  throw new Error(`Expected error containing ${message}`);
}
Deno.test("document paths are deterministic and bound to invoice snapshot identity", ()=>{
  const id = "123e4567-e89b-42d3-a456-426614174000";
  const hash = "a".repeat(64);
  assertEquals(expectedObjectPath(id, hash), `invoices/${id}/${hash}.pdf`);
  assertThrows(()=>expectedObjectPath("../other", hash), "invalid_invoice_identity");
  assertThrows(()=>expectedObjectPath(id, "bad"), "invalid_invoice_identity");
  assertEquals(isInvoiceId("../../another-invoice"), false);
});
Deno.test("registered invoices fail closed when seller legal or VAT data is missing", ()=>{
  const snapshot = {
    seller: {
      legal_name: "Cafe",
      vat_number: "310000000000003",
      address_en: "Riyadh"
    },
    issued_at: "2026-11-01T10:00:00Z",
    currency_code: "SAR",
    lines: [
      {
        name_ar: "قهوة",
        quantity: 1,
        unit_price: 10,
        line_total: 10
      }
    ]
  };
  validateInvoiceSnapshot(snapshot, "simplified");
  assertThrows(()=>validateInvoiceSnapshot({
      ...snapshot,
      seller: {
        legal_name: "Cafe"
      }
    }, "simplified"), "seller_tax_configuration_missing");
  assertThrows(()=>validateInvoiceSnapshot({
      ...snapshot,
      lines: []
    }, "simplified"), "invoice_line_name_missing");
  assertThrows(()=>validateInvoiceSnapshot({
      ...snapshot,
      seller: {
        legal_name: "Cafe",
        vat_number: "123",
        address_en: "Riyadh"
      }
    }, "simplified"), "seller_vat_number_invalid");
  assertThrows(()=>validateInvoiceSnapshot({
      ...snapshot,
      seller: {
        legal_name: "Cafe",
        vat_number: "310000000000003"
      }
    }, "simplified"), "seller_address_missing");
  validateInvoiceSnapshot({
    ...snapshot,
    seller: {
      name_ar: "مقهى"
    }
  }, "receipt");
});
Deno.test("simplified invoice QR uses ZATCA Phase 1 five-tag TLV values", ()=>{
  const snapshot = {
    seller: {
      legal_name: "مقهى",
      vat_number: "310000000000003",
      address_ar: "الرياض"
    },
    issued_at: "2026-11-01T10:00:01.456Z",
    grand_total: 115,
    vat_amount: 15
  };
  const bytes = Uint8Array.from(atob(buildZatcaPhaseOneQrPayload(snapshot)), (character)=>character.charCodeAt(0));
  const fields = [];
  let offset = 0;
  while(offset < bytes.length){
    const tag = bytes[offset++];
    const length = bytes[offset++];
    if (tag !== fields.length + 1) throw new Error(`Unexpected QR tag ${tag}`);
    fields.push(new TextDecoder().decode(bytes.slice(offset, offset + length)));
    offset += length;
  }
  assertEquals(fields, [
    "مقهى",
    "310000000000003",
    "2026-11-01T10:00:01Z",
    "115.00",
    "15.00"
  ]);
});
Deno.test("test invoice QR is structure-only and uses no legal VAT identifier", ()=>{
  const snapshot = {
    test_only: true,
    test_run_id: "b105bd82-18df-4e6a-9b10-306d5ed5e1bc",
    test_qr_structure_only: true,
    document_watermark: "TEST ONLY — NOT A TAX INVOICE",
    seller: {
      seller_label: "TEST ONLY — NOT A LEGAL SELLER",
      address_label: "TEST ONLY — NOT A REAL ADDRESS",
      tax_identity_status: "not_a_legal_registration"
    },
    issued_at: "2026-11-24T10:00:01.456Z",
    grand_total: 115,
    vat_amount: 15,
    currency_code: "SAR",
    lines: [
      {
        name_en: "Test item",
        quantity: 1,
        unit_price: 100,
        line_total: 100
      }
    ]
  };
  validateInvoiceSnapshot(snapshot, "test_simplified");
  const bytes = Uint8Array.from(atob(buildZatcaPhaseOneQrPayload(snapshot)), (character)=>character.charCodeAt(0));
  const fields = [];
  let offset = 0;
  while(offset < bytes.length){
    const tag = bytes[offset++];
    const length = bytes[offset++];
    if (tag !== fields.length + 1) throw new Error(`Unexpected QR tag ${tag}`);
    fields.push(new TextDecoder().decode(bytes.slice(offset, offset + length)));
    offset += length;
  }
  assertEquals(fields, [
    "TEST ONLY — NOT A LEGAL SELLER",
    "TEST ONLY — NOT A LEGAL VAT NUMBER",
    "2026-11-24T10:00:01Z",
    "115.00",
    "15.00"
  ]);
  assertThrows(()=>validateInvoiceSnapshot({
      ...snapshot,
      test_qr_structure_only: false
    }, "test_simplified"), "invalid_test_invoice_snapshot");
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9pbnZvaWNlLWRvY3VtZW50cy9pbmRleC50ZXN0LnRzIl0sInNvdXJjZXNDb250ZW50IjpbImltcG9ydCB7XG4gIGJ1aWxkWmF0Y2FQaGFzZU9uZVFyUGF5bG9hZCxcbiAgZXhwZWN0ZWRPYmplY3RQYXRoLFxuICBpc0ludm9pY2VJZCxcbiAgdmFsaWRhdGVJbnZvaWNlU25hcHNob3QsXG59IGZyb20gXCIuL2NvbnRyYWN0LnRzXCI7XG5cbmZ1bmN0aW9uIGFzc2VydEVxdWFscyhhY3R1YWw6IHVua25vd24sIGV4cGVjdGVkOiB1bmtub3duKTogdm9pZCB7XG4gIGlmIChKU09OLnN0cmluZ2lmeShhY3R1YWwpICE9PSBKU09OLnN0cmluZ2lmeShleHBlY3RlZCkpIHtcbiAgICB0aHJvdyBuZXcgRXJyb3IoXG4gICAgICBgRXhwZWN0ZWQgJHtKU09OLnN0cmluZ2lmeShleHBlY3RlZCl9LCBnb3QgJHtKU09OLnN0cmluZ2lmeShhY3R1YWwpfWAsXG4gICAgKTtcbiAgfVxufVxuXG5mdW5jdGlvbiBhc3NlcnRUaHJvd3MoYWN0aW9uOiAoKSA9PiB1bmtub3duLCBtZXNzYWdlOiBzdHJpbmcpOiB2b2lkIHtcbiAgdHJ5IHtcbiAgICBhY3Rpb24oKTtcbiAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICBpZiAoZXJyb3IgaW5zdGFuY2VvZiBFcnJvciAmJiBlcnJvci5tZXNzYWdlLmluY2x1ZGVzKG1lc3NhZ2UpKSByZXR1cm47XG4gICAgdGhyb3cgZXJyb3I7XG4gIH1cbiAgdGhyb3cgbmV3IEVycm9yKGBFeHBlY3RlZCBlcnJvciBjb250YWluaW5nICR7bWVzc2FnZX1gKTtcbn1cblxuRGVuby50ZXN0KFwiZG9jdW1lbnQgcGF0aHMgYXJlIGRldGVybWluaXN0aWMgYW5kIGJvdW5kIHRvIGludm9pY2Ugc25hcHNob3QgaWRlbnRpdHlcIiwgKCkgPT4ge1xuICBjb25zdCBpZCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCI7XG4gIGNvbnN0IGhhc2ggPSBcImFcIi5yZXBlYXQoNjQpO1xuICBhc3NlcnRFcXVhbHMoZXhwZWN0ZWRPYmplY3RQYXRoKGlkLCBoYXNoKSwgYGludm9pY2VzLyR7aWR9LyR7aGFzaH0ucGRmYCk7XG4gIGFzc2VydFRocm93cyhcbiAgICAoKSA9PiBleHBlY3RlZE9iamVjdFBhdGgoXCIuLi9vdGhlclwiLCBoYXNoKSxcbiAgICBcImludmFsaWRfaW52b2ljZV9pZGVudGl0eVwiLFxuICApO1xuICBhc3NlcnRUaHJvd3MoKCkgPT4gZXhwZWN0ZWRPYmplY3RQYXRoKGlkLCBcImJhZFwiKSwgXCJpbnZhbGlkX2ludm9pY2VfaWRlbnRpdHlcIik7XG4gIGFzc2VydEVxdWFscyhpc0ludm9pY2VJZChcIi4uLy4uL2Fub3RoZXItaW52b2ljZVwiKSwgZmFsc2UpO1xufSk7XG5cbkRlbm8udGVzdChcInJlZ2lzdGVyZWQgaW52b2ljZXMgZmFpbCBjbG9zZWQgd2hlbiBzZWxsZXIgbGVnYWwgb3IgVkFUIGRhdGEgaXMgbWlzc2luZ1wiLCAoKSA9PiB7XG4gIGNvbnN0IHNuYXBzaG90ID0ge1xuICAgIHNlbGxlcjoge1xuICAgICAgbGVnYWxfbmFtZTogXCJDYWZlXCIsXG4gICAgICB2YXRfbnVtYmVyOiBcIjMxMDAwMDAwMDAwMDAwM1wiLFxuICAgICAgYWRkcmVzc19lbjogXCJSaXlhZGhcIixcbiAgICB9LFxuICAgIGlzc3VlZF9hdDogXCIyMDI2LTExLTAxVDEwOjAwOjAwWlwiLFxuICAgIGN1cnJlbmN5X2NvZGU6IFwiU0FSXCIsXG4gICAgbGluZXM6IFt7IG5hbWVfYXI6IFwi2YLZh9mI2KlcIiwgcXVhbnRpdHk6IDEsIHVuaXRfcHJpY2U6IDEwLCBsaW5lX3RvdGFsOiAxMCB9XSxcbiAgfTtcbiAgdmFsaWRhdGVJbnZvaWNlU25hcHNob3Qoc25hcHNob3QsIFwic2ltcGxpZmllZFwiKTtcbiAgYXNzZXJ0VGhyb3dzKFxuICAgICgpID0+XG4gICAgICB2YWxpZGF0ZUludm9pY2VTbmFwc2hvdChcbiAgICAgICAgeyAuLi5zbmFwc2hvdCwgc2VsbGVyOiB7IGxlZ2FsX25hbWU6IFwiQ2FmZVwiIH0gfSxcbiAgICAgICAgXCJzaW1wbGlmaWVkXCIsXG4gICAgICApLFxuICAgIFwic2VsbGVyX3RheF9jb25maWd1cmF0aW9uX21pc3NpbmdcIixcbiAgKTtcbiAgYXNzZXJ0VGhyb3dzKFxuICAgICgpID0+IHZhbGlkYXRlSW52b2ljZVNuYXBzaG90KHsgLi4uc25hcHNob3QsIGxpbmVzOiBbXSB9LCBcInNpbXBsaWZpZWRcIiksXG4gICAgXCJpbnZvaWNlX2xpbmVfbmFtZV9taXNzaW5nXCIsXG4gICk7XG4gIGFzc2VydFRocm93cyhcbiAgICAoKSA9PlxuICAgICAgdmFsaWRhdGVJbnZvaWNlU25hcHNob3Qoe1xuICAgICAgICAuLi5zbmFwc2hvdCxcbiAgICAgICAgc2VsbGVyOiB7IGxlZ2FsX25hbWU6IFwiQ2FmZVwiLCB2YXRfbnVtYmVyOiBcIjEyM1wiLCBhZGRyZXNzX2VuOiBcIlJpeWFkaFwiIH0sXG4gICAgICB9LCBcInNpbXBsaWZpZWRcIiksXG4gICAgXCJzZWxsZXJfdmF0X251bWJlcl9pbnZhbGlkXCIsXG4gICk7XG4gIGFzc2VydFRocm93cyhcbiAgICAoKSA9PlxuICAgICAgdmFsaWRhdGVJbnZvaWNlU25hcHNob3Qoe1xuICAgICAgICAuLi5zbmFwc2hvdCxcbiAgICAgICAgc2VsbGVyOiB7IGxlZ2FsX25hbWU6IFwiQ2FmZVwiLCB2YXRfbnVtYmVyOiBcIjMxMDAwMDAwMDAwMDAwM1wiIH0sXG4gICAgICB9LCBcInNpbXBsaWZpZWRcIiksXG4gICAgXCJzZWxsZXJfYWRkcmVzc19taXNzaW5nXCIsXG4gICk7XG4gIHZhbGlkYXRlSW52b2ljZVNuYXBzaG90KFxuICAgIHsgLi4uc25hcHNob3QsIHNlbGxlcjogeyBuYW1lX2FyOiBcItmF2YLZh9mJXCIgfSB9LFxuICAgIFwicmVjZWlwdFwiLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcInNpbXBsaWZpZWQgaW52b2ljZSBRUiB1c2VzIFpBVENBIFBoYXNlIDEgZml2ZS10YWcgVExWIHZhbHVlc1wiLCAoKSA9PiB7XG4gIGNvbnN0IHNuYXBzaG90ID0ge1xuICAgIHNlbGxlcjoge1xuICAgICAgbGVnYWxfbmFtZTogXCLZhdmC2YfZiVwiLFxuICAgICAgdmF0X251bWJlcjogXCIzMTAwMDAwMDAwMDAwMDNcIixcbiAgICAgIGFkZHJlc3NfYXI6IFwi2KfZhNix2YrYp9i2XCIsXG4gICAgfSxcbiAgICBpc3N1ZWRfYXQ6IFwiMjAyNi0xMS0wMVQxMDowMDowMS40NTZaXCIsXG4gICAgZ3JhbmRfdG90YWw6IDExNSxcbiAgICB2YXRfYW1vdW50OiAxNSxcbiAgfTtcbiAgY29uc3QgYnl0ZXMgPSBVaW50OEFycmF5LmZyb20oXG4gICAgYXRvYihidWlsZFphdGNhUGhhc2VPbmVRclBheWxvYWQoc25hcHNob3QpKSxcbiAgICAoY2hhcmFjdGVyKSA9PiBjaGFyYWN0ZXIuY2hhckNvZGVBdCgwKSxcbiAgKTtcbiAgY29uc3QgZmllbGRzOiBzdHJpbmdbXSA9IFtdO1xuICBsZXQgb2Zmc2V0ID0gMDtcbiAgd2hpbGUgKG9mZnNldCA8IGJ5dGVzLmxlbmd0aCkge1xuICAgIGNvbnN0IHRhZyA9IGJ5dGVzW29mZnNldCsrXTtcbiAgICBjb25zdCBsZW5ndGggPSBieXRlc1tvZmZzZXQrK107XG4gICAgaWYgKHRhZyAhPT0gZmllbGRzLmxlbmd0aCArIDEpIHRocm93IG5ldyBFcnJvcihgVW5leHBlY3RlZCBRUiB0YWcgJHt0YWd9YCk7XG4gICAgZmllbGRzLnB1c2gobmV3IFRleHREZWNvZGVyKCkuZGVjb2RlKGJ5dGVzLnNsaWNlKG9mZnNldCwgb2Zmc2V0ICsgbGVuZ3RoKSkpO1xuICAgIG9mZnNldCArPSBsZW5ndGg7XG4gIH1cbiAgYXNzZXJ0RXF1YWxzKGZpZWxkcywgW1xuICAgIFwi2YXZgtmH2YlcIixcbiAgICBcIjMxMDAwMDAwMDAwMDAwM1wiLFxuICAgIFwiMjAyNi0xMS0wMVQxMDowMDowMVpcIixcbiAgICBcIjExNS4wMFwiLFxuICAgIFwiMTUuMDBcIixcbiAgXSk7XG59KTtcblxuRGVuby50ZXN0KFwidGVzdCBpbnZvaWNlIFFSIGlzIHN0cnVjdHVyZS1vbmx5IGFuZCB1c2VzIG5vIGxlZ2FsIFZBVCBpZGVudGlmaWVyXCIsICgpID0+IHtcbiAgY29uc3Qgc25hcHNob3QgPSB7XG4gICAgdGVzdF9vbmx5OiB0cnVlLFxuICAgIHRlc3RfcnVuX2lkOiBcImIxMDViZDgyLTE4ZGYtNGU2YS05YjEwLTMwNmQ1ZWQ1ZTFiY1wiLFxuICAgIHRlc3RfcXJfc3RydWN0dXJlX29ubHk6IHRydWUsXG4gICAgZG9jdW1lbnRfd2F0ZXJtYXJrOiBcIlRFU1QgT05MWSDigJQgTk9UIEEgVEFYIElOVk9JQ0VcIixcbiAgICBzZWxsZXI6IHtcbiAgICAgIHNlbGxlcl9sYWJlbDogXCJURVNUIE9OTFkg4oCUIE5PVCBBIExFR0FMIFNFTExFUlwiLFxuICAgICAgYWRkcmVzc19sYWJlbDogXCJURVNUIE9OTFkg4oCUIE5PVCBBIFJFQUwgQUREUkVTU1wiLFxuICAgICAgdGF4X2lkZW50aXR5X3N0YXR1czogXCJub3RfYV9sZWdhbF9yZWdpc3RyYXRpb25cIixcbiAgICB9LFxuICAgIGlzc3VlZF9hdDogXCIyMDI2LTExLTI0VDEwOjAwOjAxLjQ1NlpcIixcbiAgICBncmFuZF90b3RhbDogMTE1LFxuICAgIHZhdF9hbW91bnQ6IDE1LFxuICAgIGN1cnJlbmN5X2NvZGU6IFwiU0FSXCIsXG4gICAgbGluZXM6IFt7XG4gICAgICBuYW1lX2VuOiBcIlRlc3QgaXRlbVwiLFxuICAgICAgcXVhbnRpdHk6IDEsXG4gICAgICB1bml0X3ByaWNlOiAxMDAsXG4gICAgICBsaW5lX3RvdGFsOiAxMDAsXG4gICAgfV0sXG4gIH07XG4gIHZhbGlkYXRlSW52b2ljZVNuYXBzaG90KHNuYXBzaG90LCBcInRlc3Rfc2ltcGxpZmllZFwiKTtcbiAgY29uc3QgYnl0ZXMgPSBVaW50OEFycmF5LmZyb20oXG4gICAgYXRvYihidWlsZFphdGNhUGhhc2VPbmVRclBheWxvYWQoc25hcHNob3QpKSxcbiAgICAoY2hhcmFjdGVyKSA9PiBjaGFyYWN0ZXIuY2hhckNvZGVBdCgwKSxcbiAgKTtcbiAgY29uc3QgZmllbGRzOiBzdHJpbmdbXSA9IFtdO1xuICBsZXQgb2Zmc2V0ID0gMDtcbiAgd2hpbGUgKG9mZnNldCA8IGJ5dGVzLmxlbmd0aCkge1xuICAgIGNvbnN0IHRhZyA9IGJ5dGVzW29mZnNldCsrXTtcbiAgICBjb25zdCBsZW5ndGggPSBieXRlc1tvZmZzZXQrK107XG4gICAgaWYgKHRhZyAhPT0gZmllbGRzLmxlbmd0aCArIDEpIHRocm93IG5ldyBFcnJvcihgVW5leHBlY3RlZCBRUiB0YWcgJHt0YWd9YCk7XG4gICAgZmllbGRzLnB1c2gobmV3IFRleHREZWNvZGVyKCkuZGVjb2RlKGJ5dGVzLnNsaWNlKG9mZnNldCwgb2Zmc2V0ICsgbGVuZ3RoKSkpO1xuICAgIG9mZnNldCArPSBsZW5ndGg7XG4gIH1cbiAgYXNzZXJ0RXF1YWxzKGZpZWxkcywgW1xuICAgIFwiVEVTVCBPTkxZIOKAlCBOT1QgQSBMRUdBTCBTRUxMRVJcIixcbiAgICBcIlRFU1QgT05MWSDigJQgTk9UIEEgTEVHQUwgVkFUIE5VTUJFUlwiLFxuICAgIFwiMjAyNi0xMS0yNFQxMDowMDowMVpcIixcbiAgICBcIjExNS4wMFwiLFxuICAgIFwiMTUuMDBcIixcbiAgXSk7XG4gIGFzc2VydFRocm93cyhcbiAgICAoKSA9PlxuICAgICAgdmFsaWRhdGVJbnZvaWNlU25hcHNob3QoXG4gICAgICAgIHsgLi4uc25hcHNob3QsIHRlc3RfcXJfc3RydWN0dXJlX29ubHk6IGZhbHNlIH0sXG4gICAgICAgIFwidGVzdF9zaW1wbGlmaWVkXCIsXG4gICAgICApLFxuICAgIFwiaW52YWxpZF90ZXN0X2ludm9pY2Vfc25hcHNob3RcIixcbiAgKTtcbn0pO1xuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLFNBQ0UsMkJBQTJCLEVBQzNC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
// denoCacheMetadata=7505394522915594767,1640529622836587024