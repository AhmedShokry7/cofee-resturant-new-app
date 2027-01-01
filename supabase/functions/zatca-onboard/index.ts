import { createClient } from "npm:@supabase/supabase-js@2.57.4";
import { isAuthorizedSupabaseProjectUrl } from "../_shared/supabase_project.ts";
import { activeWrapKeyVersion, wrappingKeyBytes } from "./key_version.ts";
import {
  buildCsr,
  certificateFromToken,
  FatooraClient,
  generatePrivateKey,
  onboard,
  readCertificate,
} from "npm:@rawasi/zatca@0.35.0";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
const b64 = (bytes: Uint8Array) =>
  btoa(Array.from(bytes, (x) => String.fromCharCode(x)).join(""));
const unb64 = (value: string) =>
  Uint8Array.from(atob(value.replace(/^\\x/, "")), (x) => x.charCodeAt(0));
const arrayBuffer = (bytes: Uint8Array): ArrayBuffer => {
  const copy = new ArrayBuffer(bytes.byteLength);
  new Uint8Array(copy).set(bytes);
  return copy;
};
const messages = (items: any[] = []) =>
  items.map((x) => ({
    type: x.type,
    code: x.code,
    category: x.category,
    message: x.message,
    status: x.status,
  }));
const safeCheck = (x: any) => ({
  kind: x.kind,
  status: x.status,
  passed: x.passed,
  errors: messages(x.errors),
  warnings: messages(x.warnings),
});

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response(null, { headers: cors });
  }
  if (request.method !== "POST") {
    return reply({ error: "method_not_allowed" }, 405);
  }
  try {
    const authorization = request.headers.get("Authorization");
    if (!authorization?.startsWith("Bearer ")) {
      return reply({ error: "authentication_required" }, 401);
    }
    const url = Deno.env.get("SUPABASE_URL") ?? "";
    if (!isAuthorizedSupabaseProjectUrl(url)) {
      return reply({ error: "unapproved_backend_project" }, 503);
    }
    const user = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: auth } = await user.auth.getUser();
    if (!auth.user) return reply({ error: "authentication_required" }, 401);
    const requestBody = await request.json();
    const unitId = requestBody.unit_id;
    const environment = requestBody.environment;
    const otp = requestBody.otp;
    const renew = requestBody.renew === true;
    if (
      typeof unitId !== "string" ||
      !["sandbox", "simulation", "production"].includes(environment) ||
      typeof otp !== "string" || !/^\d{6}$/.test(otp)
    ) {
      return reply({ error: "invalid_request" }, 400);
    }
    if (environment === "production") {
      return reply({ error: "production_activation_blocked" }, 403);
    }
    const { data: grant, error: grantError } = await user.rpc(
      "admin_zatca_authorize_onboarding",
      { p_unit_id: unitId, p_environment: environment },
    );
    if (
      grantError || grant?.allowed !== true ||
      (environment !== "sandbox" && grant?.owner_authorized !== true)
    ) {
      return reply({ error: "owner_or_settings_permission_required" }, 403);
    }
    if (environment === "sandbox" && otp !== "123345") {
      return reply({ error: "sandbox_uses_fixed_test_otp" }, 400);
    }
    const service = createClient(
      url,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
      {
        auth: { persistSession: false, autoRefreshToken: false },
      },
    );
    const { data: context, error: unitError } = await service.rpc(
      "admin_zatca_onboarding_context",
      { p_unit_id: unitId },
    );
    const unit = context?.unit;
    if (unitError || !unit || unit.environment !== environment) {
      return reply({ error: "unit_not_found" }, 404);
    }
    let seller = context.seller;
    if (environment === "sandbox") {
      seller = {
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
    }
    const a = seller.address;
    if (
      !seller.name || !/^3\d{13}3$/.test(seller.vatNumber ?? "") ||
      !seller.crNumber || !a?.street || !a?.district || !a?.city ||
      !/^\d{4}$/.test(a.buildingNumber ?? "") ||
      !/^\d{4}$/.test(a.additionalNumber ?? "") ||
      !/^\d{5}$/.test(a.postalCode ?? "") || a.country !== "SA"
    ) {
      return reply({ error: "establishment_configuration_incomplete" }, 422);
    }
    const client = new FatooraClient(environment);
    const keyVersion = activeWrapKeyVersion(
      environment,
      (name) => Deno.env.get(name),
    );
    const key = wrappingKeyBytes(
      environment,
      keyVersion,
      (name) => Deno.env.get(name),
    );
    const wrapContext = new TextEncoder().encode(
      `zatca:${unitId}:${environment}`,
    );
    let privateKeyPem: string;
    let credentials: any;
    let checks: any[] = [];
    if (renew) {
      if (
        !unit.credential_ciphertext || !unit.credential_nonce ||
        !unit.credential_tag
      ) {
        return reply({ error: "no_existing_certificate" }, 409);
      }
      const existingVersion = Number(unit.credential_key_version ?? 1);
      const existingKey = wrappingKeyBytes(
        environment,
        existingVersion,
        (name) => Deno.env.get(name),
      );
      const decrypt = await crypto.subtle.importKey(
        "raw",
        arrayBuffer(existingKey),
        "AES-GCM",
        false,
        ["decrypt"],
      );
      const packed = new Uint8Array([
        ...unb64(unit.credential_ciphertext),
        ...unb64(unit.credential_tag),
      ]);
      const plain = await crypto.subtle.decrypt(
        {
          name: "AES-GCM",
          iv: unb64(unit.credential_nonce),
          additionalData: wrapContext,
          tagLength: 128,
        },
        decrypt,
        packed,
      );
      const existing = JSON.parse(new TextDecoder().decode(plain));
      privateKeyPem = generatePrivateKey();
      const csr = buildCsr({
        environment,
        vatNumber: seller.vatNumber,
        organizationName: seller.name,
        organizationUnit: unit.organization_unit,
        commonName: unit.common_name,
        serialNumber: unit.serial_number,
        invoiceType: unit.invoice_type,
        location: a.city,
        industry: unit.business_activity,
      }, privateKeyPem);
      credentials = await client.renewProductionCsid(
        existing.credentials,
        csr,
        otp,
      );
    } else {
      const result = await onboard(client, {
        seller,
        otp,
        now: new Date(),
        csr: {
          vatNumber: seller.vatNumber,
          organizationName: seller.name,
          organizationUnit: unit.organization_unit,
          commonName: unit.common_name,
          serialNumber: unit.serial_number,
          invoiceType: unit.invoice_type,
          location: a.city,
          industry: unit.business_activity,
        },
      });
      if ("failed" in result) {
        return reply({
          error: "compliance_checks_failed",
          checks: result.failed.map(safeCheck),
        }, 422);
      }
      privateKeyPem = result.privateKeyPem;
      credentials = result.production;
      checks = result.checks;
    }
    const certificate = readCertificate(
      certificateFromToken(credentials.token),
    );
    const encrypt = await crypto.subtle.importKey(
      "raw",
      arrayBuffer(key),
      "AES-GCM",
      false,
      ["encrypt"],
    );
    const nonce = crypto.getRandomValues(new Uint8Array(12));
    const packed = new Uint8Array(
      await crypto.subtle.encrypt(
        { name: "AES-GCM", iv: nonce, additionalData: wrapContext },
        encrypt,
        new TextEncoder().encode(
          JSON.stringify({ privateKeyPem, credentials }),
        ),
      ),
    );
    const { error: saveError } = await service.rpc(
      "admin_zatca_finish_onboarding_v2",
      {
        p_unit_id: unitId,
        p_ciphertext: b64(packed.slice(0, -16)),
        p_nonce: b64(nonce),
        p_tag: b64(packed.slice(-16)),
        p_certificate_expires_at: certificate.notAfter.toISOString(),
        p_compliance_status: checks.some((x) => x.warnings.length)
          ? "warnings"
          : "passed",
        p_compliance_results: checks.map(safeCheck),
        p_environment: environment,
        p_key_version: keyVersion,
      },
    );
    if (saveError) return reply({ error: "credential_storage_failed" }, 500);
    return reply({
      status: renew ? "renewed" : "onboarded",
      environment,
      expires_at: certificate.notAfter.toISOString(),
      checks: checks.map(safeCheck),
    });
  } catch {
    return reply(
      { error: "onboarding_failed_check_environment_and_unit" },
      502,
    );
  }
});
