// Supabase Edge Function: send-email — handler
//
// Sends one in-app notification to the e-mail address of the customer it
// belongs to, through Brevo.
//
// The caller is the database, not the app: the trigger
// engagement.dispatch_email_notification() queues the request through pg_net
// when a row is inserted into engagement.notifications, exactly like the push
// trigger does. Because the caller is not a signed-in customer, the function
// is deployed with --no-verify-jwt and checks a shared secret instead.
//
// The in-app record stays the source of truth. When the mail cannot go out the
// customer still finds the message in the app and engagement.email_deliveries
// keeps the reason.
//
// Nothing about a customer is written to the console: no address, no provider
// key. The log line carries the notification id and the counts only.
//
// Secrets (set them with `supabase secrets set`):
//   EMAIL_WEBHOOK_SECRET - shared with the database trigger (kept in Vault too)
//   BREVO_API_KEY        - the restricted transactional-email API key
//   EMAIL_FROM           - the verified sender, e.g. "New Coffee <mail@domain>"
//   EMAIL_REPLY_TO       - optional, where a reply goes
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { sendEmail } from "../_shared/brevo.ts";
import { sendEmail as sendWithResend } from "../_shared/resend.ts";
import { publicImageUrlOf, storageHostOf } from "../_shared/storage_url.ts";
import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";
const authEmailTemplates = {
  signup: {
    subject: "New Coffee | Confirm your email",
    title: "Confirm your email",
    text: "Enter the code below in the app to finish creating your account."
  },
  recovery: {
    subject: "New Coffee | Reset your password",
    title: "Reset your password",
    text: "Use the link below to choose a new password."
  },
  magiclink: {
    subject: "New Coffee | Sign in",
    title: "Sign in to New Coffee",
    text: "Use the one-time code or sign-in link below."
  },
  email: {
    subject: "New Coffee | Confirm your email",
    title: "Confirm your email",
    text: "Use the code or confirmation link below to verify this address."
  },
  invite: {
    subject: "New Coffee | You are invited",
    title: "You are invited",
    text: "Use the link below to accept your invitation."
  },
  email_change: {
    subject: "New Coffee | Confirm your new email",
    title: "Confirm your new email",
    text: "Use the code or link below to confirm this change."
  },
  reauthentication: {
    subject: "New Coffee | Verify your identity",
    title: "Verify your identity",
    text: "Use this one-time code to verify your identity."
  }
};
function escapeAuthHtml(value) {
  return value.replace(/[&<>"']/g, (char)=>({
      "&": "&amp;",
      "<": "&lt;",
      ">": "&gt;",
      '"': "&quot;",
      "'": "&#39;"
    })[char]);
}
const defaultEmailDesign = {
  appNameAr: "غيم وسحب",
  appNameEn: "Ghem & Sohob",
  logoUrl: "",
  logoWidth: "160",
  cardRadius: "18",
  layoutStyle: "centered",
  showLogo: "true",
  primaryColor: "#078A75",
  buttonColor: "#078A75",
  otpCodeColor: "#078A75",
  backgroundColor: "#F3F6F5",
  surfaceColor: "#FFFFFF",
  textColor: "#172522",
  footerAr: "\u{647}\u{630}\u{647}\u{20}\u{631}\u{633}\u{627}\u{644}\u{629}\u{20}\u{622}\u{644}\u{64a}\u{629}\u{20}\u{645}\u{646}\u{20}\u{4e}\u{65}\u{77}\u{20}\u{43}\u{6f}\u{66}\u{66}\u{65}\u{65}\u{2e}",
  footerEn: "This is an automated message from New Coffee.",
  signupSubjectAr: "\u{62a}\u{623}\u{643}\u{64a}\u{62f}\u{20}\u{627}\u{644}\u{628}\u{631}\u{64a}\u{62f}\u{20}\u{627}\u{644}\u{625}\u{644}\u{643}\u{62a}\u{631}\u{648}\u{646}\u{64a}\u{20}\u{7c}\u{20}\u{4e}\u{65}\u{77}\u{20}\u{43}\u{6f}\u{66}\u{66}\u{65}\u{65}",
  signupTitleAr: "\u{62a}\u{623}\u{643}\u{64a}\u{62f}\u{20}\u{628}\u{631}\u{64a}\u{62f}\u{643}\u{20}\u{627}\u{644}\u{625}\u{644}\u{643}\u{62a}\u{631}\u{648}\u{646}\u{64a}",
  signupBodyAr: "\u{623}\u{62f}\u{62e}\u{644}\u{20}\u{631}\u{645}\u{632}\u{20}\u{627}\u{644}\u{62a}\u{62d}\u{642}\u{642}\u{20}\u{627}\u{644}\u{62a}\u{627}\u{644}\u{64a}\u{20}\u{641}\u{64a}\u{20}\u{627}\u{644}\u{62a}\u{637}\u{628}\u{64a}\u{642}\u{20}\u{644}\u{625}\u{643}\u{645}\u{627}\u{644}\u{20}\u{625}\u{646}\u{634}\u{627}\u{621}\u{20}\u{62d}\u{633}\u{627}\u{628}\u{643}\u{2e}",
  signupBodyEn: "Enter the code below to finish creating your account.",
  signupSubjectEn: "New Coffee | Confirm your email",
  signupTitleEn: "Confirm your email",
  otpLabelAr: "\u{631}\u{645}\u{632}\u{20}\u{627}\u{644}\u{62a}\u{62d}\u{642}\u{642}",
  otpLabelEn: "Verification code"
};
async function readEmailDesign(env, fetcher) {
  const url = env("SUPABASE_URL")?.replace(/\/$/, "");
  const key = env("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return defaultEmailDesign;
  try {
    const response = await fetcher(`${url}/rest/v1/email_design_settings?id=eq.default&select=config`, {
      headers: {
        apikey: key,
        Authorization: `Bearer ${key}`
      }
    });
    if (!response.ok) return defaultEmailDesign;
    const rows = await response.json();
    const stored = Array.isArray(rows) && rows[0]?.config && typeof rows[0].config === "object" ? rows[0].config : {};
    const design = Object.fromEntries(Object.entries(defaultEmailDesign).map(([name, fallback])=>[
        name,
        typeof stored[name] === "string" ? stored[name].slice(0, 2048) : fallback
      ]));
    const appResponse = await fetcher(`${url}/rest/v1/app_settings?key=eq.app_design_published&select=value&limit=1`, {
      headers: {
        apikey: key,
        Authorization: `Bearer ${key}`
      }
    });
    if (appResponse.ok) {
      const appRows = await appResponse.json();
      const appDesign = Array.isArray(appRows) && appRows[0]?.value && typeof appRows[0].value === "object" ? appRows[0].value : {};
      const theme = appDesign["theme"] && typeof appDesign["theme"] === "object" ? appDesign["theme"] : {};
      const brand = theme["brand"] && typeof theme["brand"] === "object" ? theme["brand"] : {};
      const appLogo = brand["logo_url"];
      if (!design.logoUrl && typeof appLogo === "string" && /^https:\/\//i.test(appLogo)) design.logoUrl = appLogo.slice(0, 2048);
      const appNameAr = brand["name_ar"];
      const appNameEn = brand["name_en"];
      if (design.appNameAr === defaultEmailDesign.appNameAr && typeof appNameAr === "string") design.appNameAr = appNameAr.slice(0, 180);
      if (design.appNameEn === defaultEmailDesign.appNameEn && typeof appNameEn === "string") design.appNameEn = appNameEn.slice(0, 180);
    }
    return design;
  } catch  {
    return defaultEmailDesign;
  }
}
function emailShellHtml(content, design, direction) {
  const safeColor = (name, fallback)=>/^#[0-9a-f]{6}$/i.test(design[name] ?? "") ? design[name] : fallback;
  const logoWidth = Math.max(48, Math.min(320, Number.parseInt(design.logoWidth ?? "160") || 160));
  const radius = Math.max(0, Math.min(32, Number.parseInt(design.cardRadius ?? "18") || 0));
  const logo = design.showLogo !== "false" && /^https:\/\//i.test(design.logoUrl ?? "") ? `<img src="${escapeAuthHtml(design.logoUrl)}" alt="" width="${logoWidth}" style="max-width:100%;max-height:100px;height:auto;margin:0 auto 18px">` : "";
  const appName = direction === "rtl" ? design.appNameAr : design.appNameEn;
  const footer = (direction === "rtl" ? design.footerAr : design.footerEn).replaceAll("{{app_name}}", appName);
  const align = design.layoutStyle === "simple" ? "left" : "center";
  return `<!doctype html><html dir="${direction}"><body style="margin:0;padding:24px;background:${safeColor("backgroundColor", "#F3F6F5")};font-family:Arial,sans-serif;color:${safeColor("textColor", "#172522")}"><div style="max-width:560px;margin:auto;padding:28px;background:${safeColor("surfaceColor", "#FFFFFF")};border-radius:${radius}px;text-align:${align}">${logo}<div style="color:${safeColor("primaryColor", "#078A75")};font-weight:bold">${escapeAuthHtml(appName)}</div>${content}<p style="margin-top:26px;color:#73807d;font-size:12px">${escapeAuthHtml(footer)}</p></div></body></html>`;
}
function replaceTemplate(value, variables) {
  return value.replace(/\{\{(customer_name|app_name|email|otp)\}\}/g, (_, name)=>variables[name] ?? "");
}
/// Supabase Auth Send Email Hook. Its signed request is verified before any
/// address, token or redirect is used, then the server sends through Brevo.
export async function handleAuthEmailHook(req, deps) {
  if (req.method !== "POST") return fail("method_not_allowed", 405);
  const secret = deps.env("SEND_EMAIL_HOOK_SECRET") ?? "";
  const apiKey = deps.env("BREVO_API_KEY") ?? "";
  const from = deps.env("EMAIL_FROM") ?? "";
  if (!secret || !apiKey || !from) return fail("email_not_configured", 503);
  let payload;
  try {
    const raw = await req.text();
    const verify = deps.verify ?? ((key, body, headers)=>new Webhook(key.replace(/^v1,whsec_/, "")).verify(body, Object.fromEntries(headers)));
    payload = verify(secret, raw, req.headers);
  } catch  {
    return fail("unauthorized", 401);
  }
  const action = payload.email_data?.email_action_type ?? "";
  const fetcher = deps.fetch ?? fetch;
  const design = await readEmailDesign(deps.env, fetcher);
  const language = String(payload.user?.user_metadata?.["language"] ?? payload.user?.user_metadata?.["locale"] ?? "ar").toLowerCase();
  const arabic = language.startsWith("ar");
  let template = authEmailTemplates[action];
  if (action === "signup") {
    template = {
      subject: arabic ? design.signupSubjectAr : design.signupSubjectEn,
      title: arabic ? design.signupTitleAr : design.signupTitleEn,
      text: arabic ? design.signupBodyAr : design.signupBodyEn
    };
  }
  const address = payload.user?.email?.trim() ?? "";
  const token = payload.email_data?.token ?? "";
  const tokenHash = payload.email_data?.token_hash ?? "";
  if (!template || !address || !token || !tokenHash) {
    return fail("invalid_auth_email_payload", 400);
  }
  const customerName = String(payload.user?.user_metadata?.["full_name"] ?? payload.user?.user_metadata?.["name"] ?? "").slice(0, 160);
  const appName = arabic ? design.appNameAr : design.appNameEn;
  const variables = {
    customer_name: customerName,
    app_name: appName,
    email: address,
    otp: token
  };
  template = {
    subject: replaceTemplate(template.subject, variables),
    title: replaceTemplate(template.title, variables),
    text: replaceTemplate(template.text, variables)
  };
  const otpLabel = arabic ? design.otpLabelAr ?? "\u{631}\u{645}\u{632}\u{20}\u{627}\u{644}\u{62a}\u{62d}\u{642}\u{642}" : design.otpLabelEn ?? "Verification code";
  const redirect = payload.email_data?.redirect_to || payload.email_data?.site_url || "";
  const link = action !== "signup" && redirect ? `${redirect}${redirect.includes("?") ? "&" : "?"}token_hash=${encodeURIComponent(tokenHash)}&type=${encodeURIComponent(action)}` : "";
  const result = await sendEmail(apiKey, {
    from,
    to: address,
    subject: template.subject,
    text: `${template.title}\n\n${template.text}\n\n${token}${link ? `\n\n${link}` : ""}`,
    html: emailShellHtml(`<h1>${escapeAuthHtml(template.title)}</h1><p>${escapeAuthHtml(template.text)}</p>${template.text.includes(token) ? "" : `<p style="font-size:14px">${escapeAuthHtml(otpLabel)}</p><p style="font-size:32px;letter-spacing:8px;font-weight:bold;color:${/^#[0-9a-f]{6}$/i.test(design.otpCodeColor ?? "") ? design.otpCodeColor : "#078A75"}">${escapeAuthHtml(token)}</p>`}${link ? `<p><a href="${escapeAuthHtml(link)}">Open link</a></p>` : ""}`, design, arabic ? "rtl" : "ltr"),
    replyTo: deps.env("EMAIL_REPLY_TO") ?? null
  }, fetcher);
  return result.ok ? new Response("{}", {
    status: 200,
    headers: {
      "Content-Type": "application/json"
    }
  }) : fail("email_delivery_failed", 502);
}
const invitationReasons = new Set([
  "invalid_email",
  "invalid_name",
  "unknown_role",
  "owner_only",
  "not_your_branch",
  "unknown_branch",
  "already_invited",
  "already_staff"
]);
const invitationTokenPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
async function brevoDeliveryEvent(apiKey, messageId, fetcher) {
  const url = new URL("https://api.brevo.com/v3/smtp/statistics/events");
  url.searchParams.set("messageId", messageId);
  url.searchParams.set("days", "1");
  url.searchParams.set("limit", "10");
  const response = await fetcher(url, {
    headers: {
      "api-key": apiKey
    }
  });
  if (!response.ok) return null;
  const payload = await response.json();
  if (!Array.isArray(payload?.events)) return null;
  const matching = payload.events.find((event)=>event?.messageId === messageId && typeof event?.event === "string");
  if (!matching) return null;
  const reason = typeof matching.reason === "string" ? matching.reason.split(/\s+/).map((part)=>part.includes("@") ? "[address]" : part).join(" ").slice(0, 180) : null;
  return {
    event: matching.event,
    reason
  };
}
async function waitForBrevoDeliveryEvent(apiKey, messageId, fetcher) {
  for(let attempt = 0; attempt < 3; attempt++){
    try {
      const result = await brevoDeliveryEvent(apiKey, messageId, fetcher);
      if (result) return result;
    } catch  {
    // The message send has already succeeded; delivery diagnostics are best effort.
    }
    if (attempt < 2) await new Promise((resolve)=>setTimeout(resolve, 1500));
  }
  return null;
}
function invitationPublishableKey(env) {
  const direct = env("SUPABASE_PUBLISHABLE_KEY") ?? env("SUPABASE_ANON_KEY");
  if (direct) return direct;
  try {
    const keys = JSON.parse(env("SUPABASE_PUBLISHABLE_KEYS") ?? "{}");
    return typeof keys.default === "string" ? keys.default : "";
  } catch  {
    return "";
  }
}
const canonicalAdminAppUrl = "https://ahmedshokry7.github.io/cofee-resturant-new-app/admin/";
function invitationBaseUrl(value) {
  if (!value) return null;
  try {
    const url = new URL(value);
    if (url.protocol !== "https:" || url.username || url.password || url.search || url.hash || url.searchParams.has("invite")) return null;
    return url;
  } catch  {
    return null;
  }
}
function invitationLink(base, token) {
  const url = new URL(base.toString());
  url.searchParams.set("invite", token);
  return url.toString();
}
function safeInvitationFailure(reason) {
  return jsonResponse({
    ok: false,
    reason
  }, reason === "unauthorized" ? 401 : 200, invitationCorsHeaders());
}
/// Creates an invitation through the caller's own permission-checked RPC, then
/// sends the one-time link server-side. The service role is never returned to
/// or used on behalf of the caller for the invitation RPC.
export async function handleInvitationRequest(req, deps = {
  env: (name)=>Deno.env.get(name)
}) {
  if (req.method === "OPTIONS") {
    return new Response("ok", {
      headers: invitationCorsHeaders()
    });
  }
  if (req.method !== "POST") return safeInvitationFailure("method_not_allowed");
  const env = deps.env;
  const supabaseUrl = env("SUPABASE_URL")?.replace(/\/$/, "") ?? "";
  const apiKey = invitationPublishableKey(env);
  const resendKey = env("RESEND_API_KEY") ?? "";
  const brevoKey = env("BREVO_API_KEY") ?? "";
  const from = env("EMAIL_FROM") ?? "";
  if (!supabaseUrl || !apiKey || !resendKey && !brevoKey || !from) {
    return safeInvitationFailure("email_not_configured");
  }
  const accessToken = req.headers.get("Authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!accessToken) return safeInvitationFailure("unauthorized");
  let body;
  try {
    body = await req.json();
  } catch  {
    return safeInvitationFailure("invalid_payload");
  }
  if (!body || typeof body.email !== "string" || typeof body.full_name !== "string" || typeof body.role_code !== "string" || body.branch_id !== null && body.branch_id !== undefined && typeof body.branch_id !== "string") {
    return safeInvitationFailure("invalid_payload");
  }
  // Keep the deployed app's subpath (GitHub Pages hosts it below /admin/).
  // Accept a client URL only when its host matches the browser Origin; native
  // builds use the explicit HTTPS ADMIN_APP_URL secret.
  const originUrl = invitationBaseUrl(req.headers.get("origin") ?? undefined);
  const requestedAppUrl = invitationBaseUrl(body.application_url);
  const sameOriginAppUrl = requestedAppUrl && originUrl && requestedAppUrl.host === originUrl.host ? requestedAppUrl : null;
  const appUrl = invitationBaseUrl(env("ADMIN_APP_URL")) ?? sameOriginAppUrl ?? invitationBaseUrl(req.headers.get("referer") ?? undefined) ?? originUrl ?? invitationBaseUrl(canonicalAdminAppUrl);
  if (!appUrl) return safeInvitationFailure("email_not_configured");
  const fetcher = deps.fetch ?? fetch;
  try {
    const authResponse = await fetcher(`${supabaseUrl}/auth/v1/user`, {
      headers: {
        apikey: apiKey,
        Authorization: `Bearer ${accessToken}`
      }
    });
    if (!authResponse.ok) return safeInvitationFailure("unauthorized");
    // Preserve caller identity and RLS/permission enforcement. Never substitute
    // the service role for this RPC, even though the mailer needs it later.
    const rpcResponse = await fetcher(`${supabaseUrl}/rest/v1/rpc/admin_invite_staff`, {
      method: "POST",
      headers: {
        apikey: apiKey,
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        p_email: body.email,
        p_full_name: body.full_name,
        p_role_code: body.role_code,
        p_branch_id: body.branch_id ?? null
      })
    });
    if (!rpcResponse.ok) {
      if (rpcResponse.status === 401 || rpcResponse.status === 403) {
        return safeInvitationFailure("permission_denied");
      }
      // PostgREST commonly reports SECURITY DEFINER authorization failures as
      // HTTP 400 with SQLSTATE 42501. Read only the code; never expose details.
      try {
        const error = await rpcResponse.json();
        if (error?.code === "42501") {
          return safeInvitationFailure("permission_denied");
        }
      } catch  {
      // Keep all other backend response bodies private.
      }
      return safeInvitationFailure("failed");
    }
    let invitation = await rpcResponse.json();
    if (invitation.ok !== true && invitation.reason === "already_invited") {
      const resendResponse = await fetcher(`${supabaseUrl}/rest/v1/rpc/admin_resend_staff_invitation`, {
        method: "POST",
        headers: {
          apikey: apiKey,
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json"
        },
        body: JSON.stringify({
          p_email: body.email
        })
      });
      if (!resendResponse.ok) {
        if (resendResponse.status === 401 || resendResponse.status === 403) {
          return safeInvitationFailure("permission_denied");
        }
        return safeInvitationFailure("failed");
      }
      invitation = await resendResponse.json();
    }
    if (invitation.ok !== true) {
      const reason = typeof invitation.reason === "string" && invitationReasons.has(invitation.reason) ? invitation.reason : "failed";
      return jsonResponse({
        ok: false,
        reason,
        invitation_id: invitation.invitation_id ?? null
      }, 200, invitationCorsHeaders());
    }
    if (typeof invitation.token !== "string" || !invitationTokenPattern.test(invitation.token) || typeof invitation.email !== "string" || typeof invitation.full_name !== "string") {
      return safeInvitationFailure("failed");
    }
    const link = invitationLink(appUrl, invitation.token);
    const design = await readEmailDesign(env, fetcher);
    const name = escapeAuthHtml(invitation.full_name);
    const safeLink = escapeAuthHtml(link);
    const title = "دعوة للانضمام إلى فريق العمل | Staff invitation";
    const text = `مرحبًا ${invitation.full_name}،\nتمت دعوتك للانضمام إلى فريق العمل. افتح الرابط التالي للتحقق من الدعوة وإكمال إنشاء حسابك:\n${link}\n\nHello ${invitation.full_name},\nYou have been invited to join the staff team. Open this link to verify the invitation and finish setting up your account:\n${link}\n\nالرابط صالح لمرة واحدة ولمدة سبعة أيام. This link is single-use and expires in seven days.`;
    let emailSent = false;
    try {
      const email = {
        from,
        to: invitation.email,
        subject: title,
        text,
        html: emailShellHtml(`<h1>${title}</h1><p>مرحبًا ${name}، تمت دعوتك للانضمام إلى فريق العمل.</p><p>Hello ${name}, you have been invited to join the staff team.</p><p><a href="${safeLink}" style="display:inline-block;padding:12px 20px;background:#078A75;color:#fff;text-decoration:none;border-radius:8px">فتح الدعوة / Open invitation</a></p><p>الرابط صالح لمرة واحدة ولمدة سبعة أيام.<br>This link is single-use and expires in seven days.</p>`, design, "rtl"),
        replyTo: env("EMAIL_REPLY_TO") ?? null
      };
      // Staff invitations use Brevo whenever its key is configured, matching
      // the provider used by the app's authentication OTP messages. Resend is
      // only a fallback for deployments without a Brevo key.
      let provider = brevoKey ? "brevo" : "resend";
      let result = deps.send ? await deps.send(brevoKey || resendKey, email) : brevoKey ? await sendEmail(brevoKey, email, fetcher) : await sendWithResend(resendKey, email, fetcher);
      if (!result.ok && !deps.send && brevoKey && resendKey) {
        provider = "resend";
        result = await sendWithResend(resendKey, email, fetcher);
      }
      emailSent = result.ok;
      if (emailSent) {
        console.log("staff invitation email accepted by provider", {
          provider,
          messageId: result.id ?? null
        });
        if (provider === "brevo" && result.id) {
          const delivery = await waitForBrevoDeliveryEvent(brevoKey, result.id, fetcher);
          console.log("staff invitation delivery event", {
            event: delivery?.event ?? "not_visible_yet",
            reason: delivery?.reason ?? null
          });
        }
      } else {
        const errorClass = result.error?.match(/^(resend|brevo)\s+(\d{3})/i);
        console.error("staff invitation email delivery failed", {
          provider: errorClass?.[1]?.toLowerCase() ?? (resendKey ? "resend" : "brevo"),
          status: errorClass?.[2] ?? "network_or_provider_error"
        });
      }
    } catch  {
      emailSent = false;
    }
    return jsonResponse({
      ok: true,
      email_sent: emailSent,
      acceptance_url: link,
      invitation: {
        invitation_id: invitation.invitation_id,
        token: invitation.token,
        email: invitation.email,
        expires_at: invitation.expires_at
      }
    }, 200, invitationCorsHeaders());
  } catch  {
    return safeInvitationFailure("failed");
  }
}
export function invitationCorsHeaders() {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info, x-supabase-api-version",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Max-Age": "86400"
  };
}
async function marketingChannelSkip(store, notificationId) {
  if (!store.readMarketingRecipient) return null;
  const recipient = await store.readMarketingRecipient(notificationId);
  if (!recipient) return null;
  return recipient.channel === "email" ? null : "channel_not_targeted";
}
function marketingPurposeFor(type) {
  if (type === "promo") return "promotions";
  if (type === "loyalty") return "loyalty_marketing";
  return null;
}
async function marketingEmailSkipReason(store, userId, type) {
  const purpose = marketingPurposeFor(type);
  if (!purpose) return null;
  if (!store.readMarketingConsent) return "marketing_consent_required";
  const check = await store.readMarketingConsent(userId, "email", purpose);
  if (check.status !== "granted") {
    return check.status === "revoked" ? "marketing_consent_revoked" : "marketing_consent_required";
  }
  const verified = store.readVerifiedEmail ? await store.readVerifiedEmail(userId) : null;
  const verifiedOk = verified !== null && verified.verified && verified.matchesProfile;
  return verifiedOk ? null : "email_not_verified";
}
/// Reads the notification out of the request body.
export function parseEmailNotification(body, allowedImageHost = null) {
  if (!body || typeof body !== "object") return null;
  const notificationId = body.notification_id ?? body.notificationId;
  const userId = body.user_id ?? body.userId;
  if (typeof notificationId !== "string" || typeof userId !== "string") {
    return null;
  }
  const payload = body.payload && typeof body.payload === "object" ? body.payload : {};
  return {
    notificationId,
    userId,
    type: typeof body.type === "string" ? body.type : "system",
    titleAr: typeof body.title_ar === "string" ? body.title_ar : "",
    titleEn: typeof body.title_en === "string" ? body.title_en : "",
    bodyAr: typeof body.body_ar === "string" ? body.body_ar : "",
    bodyEn: typeof body.body_en === "string" ? body.body_en : "",
    imageUrl: publicImageUrlOf(payload.image_url, allowedImageHost)
  };
}
/// The type of the notification decides which switch applies.
function preferenceKeyFor(type) {
  switch(type){
    case "order_status":
      return "orderStatus";
    case "promo":
      return "promo";
    case "loyalty":
      return "loyalty";
    case "system":
      return "system";
    default:
      return null;
  }
}
/// True when the customer reads Arabic.
function wantsArabic(language) {
  return (language ?? "").toLowerCase().startsWith("ar");
}
/// The text of the language the customer reads, with the other one as the
/// fallback so a half-filled campaign still sends something readable.
function textOf(language, arabic, english) {
  const [primary, secondary] = wantsArabic(language) ? [
    arabic,
    english
  ] : [
    english,
    arabic
  ];
  return primary.trim() || secondary.trim();
}
/// The only copy of a notification an address gets: the customer's language.
/// The other language is not appended, because a reader that did not ask for
/// it is noise in a mailbox.
export function emailContentOf(notification, language, variables = {}) {
  return {
    subject: replaceTemplate(textOf(language, notification.titleAr, notification.titleEn), variables),
    body: replaceTemplate(textOf(language, notification.bodyAr, notification.bodyEn), variables)
  };
}
/// The HTML text of a value, so a title an admin wrote cannot open a tag.
function escapeHtml(value) {
  return value.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}
/// The body of the message.
///
/// The picture is the same validated public URL the push shows, and it is left
/// out entirely when the campaign has none. A mail client cannot run scripts
/// from here, but it can still be fed a URL by an admin, so only the storage
/// objects of this project pass.
export function emailHtmlOf(notification, language, unsubscribeUrl, design = defaultEmailDesign, customerName = "", address = "") {
  const appName = wantsArabic(language) ? design.appNameAr : design.appNameEn;
  const content = emailContentOf(notification, language, {
    customer_name: customerName,
    app_name: appName,
    email: address
  });
  const rtl = wantsArabic(language);
  const image = notification.imageUrl ? `<p style="margin:16px 0"><img src="${escapeHtml(notification.imageUrl)}" alt="" width="560" style="max-width:100%;border-radius:12px;display:block"></p>` : "";
  const heading = `<h1 style="font-family:system-ui,sans-serif;font-size:18px;margin:0 0 8px">${escapeHtml(content.subject)}</h1>`;
  const paragraph = `<p style="font-family:system-ui,sans-serif;font-size:15px;line-height:1.6;margin:0;white-space:pre-wrap">${escapeHtml(content.body)}</p>`;
  const footer = `<p style="font-family:system-ui,sans-serif;font-size:12px;color:#6b7280;margin:24px 0 0">` + (rtl ? `<a href="${escapeHtml(unsubscribeUrl)}">إيقاف رسائل البريد</a>` : `<a href="${escapeHtml(unsubscribeUrl)}">Stop these e-mails</a>`) + `</p>`;
  return emailShellHtml(heading + image + paragraph + footer, design, rtl ? "rtl" : "ltr");
}
/// The hex HMAC-SHA256 of a user id.
///
/// The unsubscribe link is clicked without a session, so it has to carry its
/// own proof that it was made by this server for that customer. The secret
/// never appears in the link; only its digest over the user id does, which is
/// useless for any other customer.
export async function unsubscribeTokenFor(userId, secret) {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), {
    name: "HMAC",
    hash: "SHA-256"
  }, false, [
    "sign"
  ]);
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(userId));
  return Array.from(new Uint8Array(signature)).map((byte)=>byte.toString(16).padStart(2, "0")).join("");
}
/// The link a reader is sent. It is the address of this function, so one
/// deployment serves both the delivery and the unsubscribe.
export function unsubscribeUrlOf(requestUrl, userId, token) {
  const url = new URL(requestUrl);
  url.pathname = "/functions/v1/send-email/unsubscribe";
  url.search = new URLSearchParams({
    user_id: userId,
    token
  }).toString();
  return url.toString();
}
/// True when two digests are equal, without leaking which byte differs.
function tokensEqual(a, b) {
  if (a.length !== b.length || a.length === 0) return false;
  let diff = 0;
  for(let i = 0; i < a.length; i++)diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
/// The whole delivery of one notification.
export async function deliverEmail(notification, deps, requestUrl) {
  const store = deps.store;
  const customer = await store.readCustomer(notification.userId);
  const address = customer?.address.trim() ?? "";
  const preferences = await store.readPreferences(notification.userId) ?? {
    emailEnabled: false,
    orderStatus: true,
    promo: true,
    loyalty: true,
    system: true
  };
  const marketingSkip = await marketingChannelSkip(store, notification.notificationId) ?? await marketingEmailSkipReason(store, notification.userId, notification.type);
  if (marketingSkip) {
    await store.recordDelivery({
      notificationId: notification.notificationId,
      userId: notification.userId,
      status: "skipped",
      error: marketingSkip
    });
    return {
      sent: 0,
      failed: 0,
      skipped: true,
      reason: marketingSkip
    };
  }
  const preferenceKey = preferenceKeyFor(notification.type);
  const skipReason = !address ? "no_address" : preferences.emailEnabled !== true ? "email_disabled" : preferenceKey !== null && preferences[preferenceKey] === false ? "type_disabled" : null;
  if (skipReason) {
    // A skip is a delivery state of its own, so the admin can tell a customer
    // who switched the mail off from a send that broke.
    await store.recordDelivery({
      notificationId: notification.notificationId,
      userId: notification.userId,
      status: "skipped",
      error: skipReason
    });
    return {
      sent: 0,
      failed: 0,
      skipped: true,
      reason: skipReason
    };
  }
  const apiKey = deps.env("BREVO_API_KEY") ?? "";
  const from = deps.env("EMAIL_FROM") ?? "";
  if (!apiKey || !from) {
    await store.recordDelivery({
      notificationId: notification.notificationId,
      userId: notification.userId,
      status: "failed",
      error: "email_not_configured"
    });
    return {
      sent: 0,
      failed: 1,
      skipped: false,
      reason: "email_not_configured"
    };
  }
  const secret = deps.env("EMAIL_WEBHOOK_SECRET") ?? "";
  const design = await readEmailDesign(deps.env, deps.fetch);
  const token = await deps.unsubscribeToken(notification.userId, secret);
  const appName = wantsArabic(customer.language) ? design.appNameAr : design.appNameEn;
  const vars = {
    customer_name: customer.fullName ?? "",
    app_name: appName,
    email: address
  };
  const content = emailContentOf(notification, customer.language, vars);
  const unsubscribe = unsubscribeUrlOf(requestUrl, notification.userId, token);
  const email = {
    from,
    to: address,
    subject: content.subject,
    text: `${content.subject}\n\n${content.body}\n\n${unsubscribe}`,
    html: emailHtmlOf(notification, customer.language, unsubscribe, design, customer.fullName ?? "", address),
    replyTo: deps.env("EMAIL_REPLY_TO") ?? null,
    // RFC 8058: a reader that presses "unsubscribe" once is off, without
    // visiting a page and without a session. The link is the same one the
    // body shows, so the two can never disagree.
    headers: {
      "List-Unsubscribe": `<${unsubscribe}>`,
      "List-Unsubscribe-Post": "List-Unsubscribe=One-Click"
    }
  };
  const result = await deps.send(apiKey, email);
  if (result.ok) {
    await store.recordDelivery({
      notificationId: notification.notificationId,
      userId: notification.userId,
      status: "sent",
      error: null
    });
    return {
      sent: 1,
      failed: 0,
      skipped: false
    };
  }
  await store.recordDelivery({
    notificationId: notification.notificationId,
    userId: notification.userId,
    status: "failed",
    error: result.error ?? "unknown_error"
  });
  return {
    sent: 0,
    failed: 1,
    skipped: false,
    reason: result.error
  };
}
/// The unsubscribe route: a click from a mail client, with no session.
export async function handleUnsubscribe(req, deps) {
  const url = new URL(req.url);
  const userId = url.searchParams.get("user_id") ?? "";
  const token = url.searchParams.get("token") ?? "";
  const secret = deps.env("EMAIL_WEBHOOK_SECRET") ?? "";
  const valid = /^[0-9a-f-]{36}$/i.test(userId) && secret.length > 0 && tokensEqual(token, await deps.unsubscribeToken(userId, secret));
  if (!valid) {
    return new Response('<html><body dir="rtl"><p>رابط غير صالح</p></body></html>', {
      status: 400,
      headers: {
        "Content-Type": "text/html; charset=utf-8"
      }
    });
  }
  const done = await deps.store.setEmailDisabled(userId);
  const arabic = wantsArabic((await deps.store.readCustomer(userId))?.language ?? null);
  const message = done ? arabic ? "تم إيقاف رسائل البريد لهذا الحساب." : "E-mails are off for this account." : arabic ? "لم يتم العثور على الحساب." : "That account was not found.";
  return new Response(`<html><body dir="${arabic ? "rtl" : "ltr"}"><p>${message}</p></body></html>`, {
    status: done ? 200 : 404,
    headers: {
      "Content-Type": "text/html; charset=utf-8"
    }
  });
}
/// The Supabase side of the handler.
///
/// The service role key bypasses row level security, which is what a delivery
/// needs: the row of the customer is read without their session, and the log
/// is written without one. The address comes from the profile the customer
/// signed up with.
export function createSupabaseStore(url, serviceRoleKey) {
  const client = createClient(url, serviceRoleKey, {
    auth: {
      persistSession: false
    }
  });
  return {
    async readCustomer (userId) {
      const { data, error } = await client.from("profiles").select("email, language, full_name").eq("id", userId).maybeSingle();
      if (error) throw new Error(`read customer: ${error.message}`);
      if (!data) return null;
      return {
        address: (data.email ?? "").trim(),
        language: data.language ?? null,
        fullName: data.full_name ?? null
      };
    },
    async readPreferences (userId) {
      const { data, error } = await client.from("notification_preferences").select("email_enabled, order_status, promo, loyalty, system").eq("user_id", userId).maybeSingle();
      if (error) throw new Error(`read preferences: ${error.message}`);
      if (!data) return null;
      return {
        emailEnabled: data.email_enabled === true,
        orderStatus: data.order_status !== false,
        promo: data.promo !== false,
        loyalty: data.loyalty !== false,
        system: data.system !== false
      };
    },
    async recordDelivery (delivery) {
      const { error } = await client.from("email_deliveries").insert({
        notification_id: delivery.notificationId,
        user_id: delivery.userId,
        status: delivery.status,
        error: delivery.error
      });
      if (error) {
        // The log is a diagnostic, never a reason to fail the delivery.
        console.error("email delivery log failed:", error.message);
      }
    },
    async readMarketingRecipient (notificationId) {
      const { data, error } = await client.schema("marketing").from("campaign_recipients").select("channel, purpose").eq("notification_id", notificationId).maybeSingle();
      if (error || !data) return null;
      return {
        channel: data.channel,
        purpose: data.purpose
      };
    },
    async readMarketingConsent (userId, channel, purpose) {
      const { data, error } = await client.schema("marketing").from("consent_states").select("status").eq("user_id", userId).eq("channel", channel).eq("purpose", purpose).maybeSingle();
      if (error) return {
        status: "missing"
      };
      if (!data) return {
        status: "missing"
      };
      return {
        status: data.status === "granted" ? "granted" : "revoked"
      };
    },
    async readVerifiedEmail (userId) {
      const { data: profileData, error: profileError } = await client.from("profiles").select("email").eq("id", userId).maybeSingle();
      if (profileError || !profileData) return null;
      const profileEmail = (profileData.email ?? "").trim();
      try {
        const { data: userData, error: userError } = await client.auth.admin.getUserById(userId);
        if (userError || !userData?.user) return null;
        const authEmail = (userData.user.email ?? "").trim();
        const confirmed = userData.user.email_confirmed_at != null;
        return {
          address: profileEmail,
          authEmail: authEmail || null,
          verified: confirmed,
          matchesProfile: authEmail.toLowerCase() === profileEmail.toLowerCase() && profileEmail !== ""
        };
      } catch  {
        return null;
      }
    },
    async setEmailDisabled (userId) {
      // A definer function, because the view of the preferences is read-only
      // for anything that has no session.
      const { data, error } = await client.rpc("unsubscribe_email", {
        p_user_id: userId
      });
      if (error) {
        console.error("email unsubscribe failed:", error.message);
        return false;
      }
      return data === true;
    }
  };
}
function jsonResponse(body, status = 200, headers = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      ...Object.fromEntries(new Headers(headers))
    }
  });
}
function fail(code, status, detail) {
  return jsonResponse({
    error: code,
    detail: detail ?? null
  }, status);
}
/// The entry point of the function.
export async function handleEmailRequest(req, deps) {
  if (req.method !== "POST") {
    return fail("method_not_allowed", 405);
  }
  const env = deps?.env ?? ((name)=>Deno.env.get(name));
  const expected = env("EMAIL_WEBHOOK_SECRET") ?? "";
  const provided = req.headers.get("x-email-secret") ?? "";
  if (!expected || provided !== expected) {
    return fail("unauthorized", 401);
  }
  let body = null;
  try {
    body = await req.json();
  } catch  {
    return fail("invalid_json", 400);
  }
  const notification = parseEmailNotification(body, storageHostOf(env("SUPABASE_URL")));
  if (!notification) {
    return fail("invalid_payload", 400);
  }
  const store = deps?.store ?? createSupabaseStore(env("SUPABASE_URL") ?? "", env("SUPABASE_SERVICE_ROLE_KEY") ?? "");
  const resolved = {
    env,
    fetch: deps?.fetch ?? fetch,
    store,
    send: deps?.send ?? ((apiKey, email)=>sendEmail(apiKey, email, deps?.fetch ?? fetch)),
    unsubscribeToken: deps?.unsubscribeToken ?? ((userId, secret)=>unsubscribeTokenFor(userId, secret))
  };
  try {
    const result = await deliverEmail(notification, resolved, req.url);
    console.log(`email ${notification.notificationId} -> sent=${result.sent} failed=${result.failed} skipped=${result.skipped ? 1 : 0}`);
    return jsonResponse(result);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("email delivery failed:", message);
    // The notification itself is already stored, so a failure here is not an
    // error of the caller: the database must not retry it forever.
    return jsonResponse({
      sent: 0,
      failed: 0,
      skipped: true,
      reason: message
    });
  }
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9zZW5kLWVtYWlsL2hhbmRsZXIudHMiXSwic291cmNlc0NvbnRlbnQiOlsiLy8gU3VwYWJhc2UgRWRnZSBGdW5jdGlvbjogc2VuZC1lbWFpbCDigJQgaGFuZGxlclxyXG4vL1xyXG4vLyBTZW5kcyBvbmUgaW4tYXBwIG5vdGlmaWNhdGlvbiB0byB0aGUgZS1tYWlsIGFkZHJlc3Mgb2YgdGhlIGN1c3RvbWVyIGl0XHJcbi8vIGJlbG9uZ3MgdG8sIHRocm91Z2ggQnJldm8uXHJcbi8vXHJcbi8vIFRoZSBjYWxsZXIgaXMgdGhlIGRhdGFiYXNlLCBub3QgdGhlIGFwcDogdGhlIHRyaWdnZXJcclxuLy8gZW5nYWdlbWVudC5kaXNwYXRjaF9lbWFpbF9ub3RpZmljYXRpb24oKSBxdWV1ZXMgdGhlIHJlcXVlc3QgdGhyb3VnaCBwZ19uZXRcclxuLy8gd2hlbiBhIHJvdyBpcyBpbnNlcnRlZCBpbnRvIGVuZ2FnZW1lbnQubm90aWZpY2F0aW9ucywgZXhhY3RseSBsaWtlIHRoZSBwdXNoXHJcbi8vIHRyaWdnZXIgZG9lcy4gQmVjYXVzZSB0aGUgY2FsbGVyIGlzIG5vdCBhIHNpZ25lZC1pbiBjdXN0b21lciwgdGhlIGZ1bmN0aW9uXHJcbi8vIGlzIGRlcGxveWVkIHdpdGggLS1uby12ZXJpZnktand0IGFuZCBjaGVja3MgYSBzaGFyZWQgc2VjcmV0IGluc3RlYWQuXHJcbi8vXHJcbi8vIFRoZSBpbi1hcHAgcmVjb3JkIHN0YXlzIHRoZSBzb3VyY2Ugb2YgdHJ1dGguIFdoZW4gdGhlIG1haWwgY2Fubm90IGdvIG91dCB0aGVcclxuLy8gY3VzdG9tZXIgc3RpbGwgZmluZHMgdGhlIG1lc3NhZ2UgaW4gdGhlIGFwcCBhbmQgZW5nYWdlbWVudC5lbWFpbF9kZWxpdmVyaWVzXHJcbi8vIGtlZXBzIHRoZSByZWFzb24uXHJcbi8vXHJcbi8vIE5vdGhpbmcgYWJvdXQgYSBjdXN0b21lciBpcyB3cml0dGVuIHRvIHRoZSBjb25zb2xlOiBubyBhZGRyZXNzLCBubyBwcm92aWRlclxyXG4vLyBrZXkuIFRoZSBsb2cgbGluZSBjYXJyaWVzIHRoZSBub3RpZmljYXRpb24gaWQgYW5kIHRoZSBjb3VudHMgb25seS5cclxuLy9cclxuLy8gU2VjcmV0cyAoc2V0IHRoZW0gd2l0aCBgc3VwYWJhc2Ugc2VjcmV0cyBzZXRgKTpcclxuLy8gICBFTUFJTF9XRUJIT09LX1NFQ1JFVCAtIHNoYXJlZCB3aXRoIHRoZSBkYXRhYmFzZSB0cmlnZ2VyIChrZXB0IGluIFZhdWx0IHRvbylcclxuLy8gICBCUkVWT19BUElfS0VZICAgICAgICAtIHRoZSByZXN0cmljdGVkIHRyYW5zYWN0aW9uYWwtZW1haWwgQVBJIGtleVxyXG4vLyAgIEVNQUlMX0ZST00gICAgICAgICAgIC0gdGhlIHZlcmlmaWVkIHNlbmRlciwgZS5nLiBcIk5ldyBDb2ZmZWUgPG1haWxAZG9tYWluPlwiXHJcbi8vICAgRU1BSUxfUkVQTFlfVE8gICAgICAgLSBvcHRpb25hbCwgd2hlcmUgYSByZXBseSBnb2VzXHJcblxyXG5pbXBvcnQgeyBjcmVhdGVDbGllbnQgfSBmcm9tIFwiaHR0cHM6Ly9lc20uc2gvQHN1cGFiYXNlL3N1cGFiYXNlLWpzQDJcIjtcclxuaW1wb3J0IHtcclxuICB0eXBlIEJyZXZvRW1haWwsXHJcbiAgdHlwZSBCcmV2b1Jlc3VsdCxcclxuICBzZW5kRW1haWwsXHJcbn0gZnJvbSBcIi4uL19zaGFyZWQvYnJldm8udHNcIjtcclxuaW1wb3J0IHtcclxuICB0eXBlIFJlc2VuZEVtYWlsLFxyXG4gIHR5cGUgUmVzZW5kUmVzdWx0LFxyXG4gIHNlbmRFbWFpbCBhcyBzZW5kV2l0aFJlc2VuZCxcclxufSBmcm9tIFwiLi4vX3NoYXJlZC9yZXNlbmQudHNcIjtcclxuaW1wb3J0IHsgcHVibGljSW1hZ2VVcmxPZiwgc3RvcmFnZUhvc3RPZiB9IGZyb20gXCIuLi9fc2hhcmVkL3N0b3JhZ2VfdXJsLnRzXCI7XHJcbmltcG9ydCB7IFdlYmhvb2sgfSBmcm9tIFwiaHR0cHM6Ly9lc20uc2gvc3RhbmRhcmR3ZWJob29rc0AxLjAuMFwiO1xyXG5cclxudHlwZSBBdXRoSG9va1BheWxvYWQgPSB7XHJcbiAgdXNlcj86IHsgZW1haWw/OiBzdHJpbmc7IHVzZXJfbWV0YWRhdGE/OiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiB9O1xyXG4gIGVtYWlsX2RhdGE/OiB7XHJcbiAgICB0b2tlbj86IHN0cmluZztcclxuICAgIHRva2VuX2hhc2g/OiBzdHJpbmc7XHJcbiAgICByZWRpcmVjdF90bz86IHN0cmluZztcclxuICAgIHNpdGVfdXJsPzogc3RyaW5nO1xyXG4gICAgZW1haWxfYWN0aW9uX3R5cGU/OiBzdHJpbmc7XHJcbiAgfTtcclxufTtcclxuXHJcbmNvbnN0IGF1dGhFbWFpbFRlbXBsYXRlczogUmVjb3JkPFxyXG4gIHN0cmluZyxcclxuICB7IHN1YmplY3Q6IHN0cmluZzsgdGl0bGU6IHN0cmluZzsgdGV4dDogc3RyaW5nIH1cclxuPiA9IHtcclxuICBzaWdudXA6IHtcclxuICAgIHN1YmplY3Q6IFwiTmV3IENvZmZlZSB8IENvbmZpcm0geW91ciBlbWFpbFwiLFxyXG4gICAgdGl0bGU6IFwiQ29uZmlybSB5b3VyIGVtYWlsXCIsXHJcbiAgICB0ZXh0OiBcIkVudGVyIHRoZSBjb2RlIGJlbG93IGluIHRoZSBhcHAgdG8gZmluaXNoIGNyZWF0aW5nIHlvdXIgYWNjb3VudC5cIixcclxuICB9LFxyXG4gIHJlY292ZXJ5OiB7XHJcbiAgICBzdWJqZWN0OiBcIk5ldyBDb2ZmZWUgfCBSZXNldCB5b3VyIHBhc3N3b3JkXCIsXHJcbiAgICB0aXRsZTogXCJSZXNldCB5b3VyIHBhc3N3b3JkXCIsXHJcbiAgICB0ZXh0OiBcIlVzZSB0aGUgbGluayBiZWxvdyB0byBjaG9vc2UgYSBuZXcgcGFzc3dvcmQuXCIsXHJcbiAgfSxcclxuICBtYWdpY2xpbms6IHtcclxuICAgIHN1YmplY3Q6IFwiTmV3IENvZmZlZSB8IFNpZ24gaW5cIixcclxuICAgIHRpdGxlOiBcIlNpZ24gaW4gdG8gTmV3IENvZmZlZVwiLFxyXG4gICAgdGV4dDogXCJVc2UgdGhlIG9uZS10aW1lIGNvZGUgb3Igc2lnbi1pbiBsaW5rIGJlbG93LlwiLFxyXG4gIH0sXHJcbiAgZW1haWw6IHtcclxuICAgIHN1YmplY3Q6IFwiTmV3IENvZmZlZSB8IENvbmZpcm0geW91ciBlbWFpbFwiLFxyXG4gICAgdGl0bGU6IFwiQ29uZmlybSB5b3VyIGVtYWlsXCIsXHJcbiAgICB0ZXh0OiBcIlVzZSB0aGUgY29kZSBvciBjb25maXJtYXRpb24gbGluayBiZWxvdyB0byB2ZXJpZnkgdGhpcyBhZGRyZXNzLlwiLFxyXG4gIH0sXHJcbiAgaW52aXRlOiB7XHJcbiAgICBzdWJqZWN0OiBcIk5ldyBDb2ZmZWUgfCBZb3UgYXJlIGludml0ZWRcIixcclxuICAgIHRpdGxlOiBcIllvdSBhcmUgaW52aXRlZFwiLFxyXG4gICAgdGV4dDogXCJVc2UgdGhlIGxpbmsgYmVsb3cgdG8gYWNjZXB0IHlvdXIgaW52aXRhdGlvbi5cIixcclxuICB9LFxyXG4gIGVtYWlsX2NoYW5nZToge1xyXG4gICAgc3ViamVjdDogXCJOZXcgQ29mZmVlIHwgQ29uZmlybSB5b3VyIG5ldyBlbWFpbFwiLFxyXG4gICAgdGl0bGU6IFwiQ29uZmlybSB5b3VyIG5ldyBlbWFpbFwiLFxyXG4gICAgdGV4dDogXCJVc2UgdGhlIGNvZGUgb3IgbGluayBiZWxvdyB0byBjb25maXJtIHRoaXMgY2hhbmdlLlwiLFxyXG4gIH0sXHJcbiAgcmVhdXRoZW50aWNhdGlvbjoge1xyXG4gICAgc3ViamVjdDogXCJOZXcgQ29mZmVlIHwgVmVyaWZ5IHlvdXIgaWRlbnRpdHlcIixcclxuICAgIHRpdGxlOiBcIlZlcmlmeSB5b3VyIGlkZW50aXR5XCIsXHJcbiAgICB0ZXh0OiBcIlVzZSB0aGlzIG9uZS10aW1lIGNvZGUgdG8gdmVyaWZ5IHlvdXIgaWRlbnRpdHkuXCIsXHJcbiAgfSxcclxufTtcclxuXHJcbmZ1bmN0aW9uIGVzY2FwZUF1dGhIdG1sKHZhbHVlOiBzdHJpbmcpOiBzdHJpbmcge1xyXG4gIHJldHVybiB2YWx1ZS5yZXBsYWNlKC9bJjw+XCInXS9nLCAoY2hhcikgPT5cclxuICAgICh7XHJcbiAgICAgIFwiJlwiOiBcIiZhbXA7XCIsXHJcbiAgICAgIFwiPFwiOiBcIiZsdDtcIixcclxuICAgICAgXCI+XCI6IFwiJmd0O1wiLFxyXG4gICAgICAnXCInOiBcIiZxdW90O1wiLFxyXG4gICAgICBcIidcIjogXCImIzM5O1wiLFxyXG4gICAgfSlbY2hhcl0hKTtcclxufVxyXG5cclxudHlwZSBFbWFpbERlc2lnbiA9IFJlY29yZDxzdHJpbmcsIHN0cmluZz47XHJcbmNvbnN0IGRlZmF1bHRFbWFpbERlc2lnbjogRW1haWxEZXNpZ24gPSB7XHJcbiAgYXBwTmFtZUFyOiBcIti62YrZhSDZiNiz2K3YqFwiLFxyXG4gIGFwcE5hbWVFbjogXCJHaGVtICYgU29ob2JcIixcclxuICBsb2dvVXJsOiBcIlwiLFxyXG4gIGxvZ29XaWR0aDogXCIxNjBcIixcclxuICBjYXJkUmFkaXVzOiBcIjE4XCIsXHJcbiAgbGF5b3V0U3R5bGU6IFwiY2VudGVyZWRcIixcclxuICBzaG93TG9nbzogXCJ0cnVlXCIsXHJcbiAgcHJpbWFyeUNvbG9yOiBcIiMwNzhBNzVcIixcclxuICBidXR0b25Db2xvcjogXCIjMDc4QTc1XCIsXHJcbiAgb3RwQ29kZUNvbG9yOiBcIiMwNzhBNzVcIixcclxuICBiYWNrZ3JvdW5kQ29sb3I6IFwiI0YzRjZGNVwiLFxyXG4gIHN1cmZhY2VDb2xvcjogXCIjRkZGRkZGXCIsXHJcbiAgdGV4dENvbG9yOiBcIiMxNzI1MjJcIixcclxuICBmb290ZXJBcjpcclxuICAgIFwiXFx1ezY0N31cXHV7NjMwfVxcdXs2NDd9XFx1ezIwfVxcdXs2MzF9XFx1ezYzM31cXHV7NjI3fVxcdXs2NDR9XFx1ezYyOX1cXHV7MjB9XFx1ezYyMn1cXHV7NjQ0fVxcdXs2NGF9XFx1ezYyOX1cXHV7MjB9XFx1ezY0NX1cXHV7NjQ2fVxcdXsyMH1cXHV7NGV9XFx1ezY1fVxcdXs3N31cXHV7MjB9XFx1ezQzfVxcdXs2Zn1cXHV7NjZ9XFx1ezY2fVxcdXs2NX1cXHV7NjV9XFx1ezJlfVwiLFxyXG4gIGZvb3RlckVuOiBcIlRoaXMgaXMgYW4gYXV0b21hdGVkIG1lc3NhZ2UgZnJvbSBOZXcgQ29mZmVlLlwiLFxyXG4gIHNpZ251cFN1YmplY3RBcjpcclxuICAgIFwiXFx1ezYyYX1cXHV7NjIzfVxcdXs2NDN9XFx1ezY0YX1cXHV7NjJmfVxcdXsyMH1cXHV7NjI3fVxcdXs2NDR9XFx1ezYyOH1cXHV7NjMxfVxcdXs2NGF9XFx1ezYyZn1cXHV7MjB9XFx1ezYyN31cXHV7NjQ0fVxcdXs2MjV9XFx1ezY0NH1cXHV7NjQzfVxcdXs2MmF9XFx1ezYzMX1cXHV7NjQ4fVxcdXs2NDZ9XFx1ezY0YX1cXHV7MjB9XFx1ezdjfVxcdXsyMH1cXHV7NGV9XFx1ezY1fVxcdXs3N31cXHV7MjB9XFx1ezQzfVxcdXs2Zn1cXHV7NjZ9XFx1ezY2fVxcdXs2NX1cXHV7NjV9XCIsXHJcbiAgc2lnbnVwVGl0bGVBcjpcclxuICAgIFwiXFx1ezYyYX1cXHV7NjIzfVxcdXs2NDN9XFx1ezY0YX1cXHV7NjJmfVxcdXsyMH1cXHV7NjI4fVxcdXs2MzF9XFx1ezY0YX1cXHV7NjJmfVxcdXs2NDN9XFx1ezIwfVxcdXs2Mjd9XFx1ezY0NH1cXHV7NjI1fVxcdXs2NDR9XFx1ezY0M31cXHV7NjJhfVxcdXs2MzF9XFx1ezY0OH1cXHV7NjQ2fVxcdXs2NGF9XCIsXHJcbiAgc2lnbnVwQm9keUFyOlxyXG4gICAgXCJcXHV7NjIzfVxcdXs2MmZ9XFx1ezYyZX1cXHV7NjQ0fVxcdXsyMH1cXHV7NjMxfVxcdXs2NDV9XFx1ezYzMn1cXHV7MjB9XFx1ezYyN31cXHV7NjQ0fVxcdXs2MmF9XFx1ezYyZH1cXHV7NjQyfVxcdXs2NDJ9XFx1ezIwfVxcdXs2Mjd9XFx1ezY0NH1cXHV7NjJhfVxcdXs2Mjd9XFx1ezY0NH1cXHV7NjRhfVxcdXsyMH1cXHV7NjQxfVxcdXs2NGF9XFx1ezIwfVxcdXs2Mjd9XFx1ezY0NH1cXHV7NjJhfVxcdXs2Mzd9XFx1ezYyOH1cXHV7NjRhfVxcdXs2NDJ9XFx1ezIwfVxcdXs2NDR9XFx1ezYyNX1cXHV7NjQzfVxcdXs2NDV9XFx1ezYyN31cXHV7NjQ0fVxcdXsyMH1cXHV7NjI1fVxcdXs2NDZ9XFx1ezYzNH1cXHV7NjI3fVxcdXs2MjF9XFx1ezIwfVxcdXs2MmR9XFx1ezYzM31cXHV7NjI3fVxcdXs2Mjh9XFx1ezY0M31cXHV7MmV9XCIsXHJcbiAgc2lnbnVwQm9keUVuOiBcIkVudGVyIHRoZSBjb2RlIGJlbG93IHRvIGZpbmlzaCBjcmVhdGluZyB5b3VyIGFjY291bnQuXCIsXHJcbiAgc2lnbnVwU3ViamVjdEVuOiBcIk5ldyBDb2ZmZWUgfCBDb25maXJtIHlvdXIgZW1haWxcIixcclxuICBzaWdudXBUaXRsZUVuOiBcIkNvbmZpcm0geW91ciBlbWFpbFwiLFxyXG4gIG90cExhYmVsQXI6IFwiXFx1ezYzMX1cXHV7NjQ1fVxcdXs2MzJ9XFx1ezIwfVxcdXs2Mjd9XFx1ezY0NH1cXHV7NjJhfVxcdXs2MmR9XFx1ezY0Mn1cXHV7NjQyfVwiLFxyXG4gIG90cExhYmVsRW46IFwiVmVyaWZpY2F0aW9uIGNvZGVcIixcclxufTtcclxuXHJcbmFzeW5jIGZ1bmN0aW9uIHJlYWRFbWFpbERlc2lnbihcclxuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZCxcclxuICBmZXRjaGVyOiB0eXBlb2YgZmV0Y2gsXHJcbik6IFByb21pc2U8RW1haWxEZXNpZ24+IHtcclxuICBjb25zdCB1cmwgPSBlbnYoXCJTVVBBQkFTRV9VUkxcIik/LnJlcGxhY2UoL1xcLyQvLCBcIlwiKTtcclxuICBjb25zdCBrZXkgPSBlbnYoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpO1xyXG4gIGlmICghdXJsIHx8ICFrZXkpIHJldHVybiBkZWZhdWx0RW1haWxEZXNpZ247XHJcbiAgdHJ5IHtcclxuICAgIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgZmV0Y2hlcihcclxuICAgICAgYCR7dXJsfS9yZXN0L3YxL2VtYWlsX2Rlc2lnbl9zZXR0aW5ncz9pZD1lcS5kZWZhdWx0JnNlbGVjdD1jb25maWdgLFxyXG4gICAgICB7IGhlYWRlcnM6IHsgYXBpa2V5OiBrZXksIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHtrZXl9YCB9IH0sXHJcbiAgICApO1xyXG4gICAgaWYgKCFyZXNwb25zZS5vaykgcmV0dXJuIGRlZmF1bHRFbWFpbERlc2lnbjtcclxuICAgIGNvbnN0IHJvd3MgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XHJcbiAgICBjb25zdCBzdG9yZWQgPSBBcnJheS5pc0FycmF5KHJvd3MpICYmIHJvd3NbMF0/LmNvbmZpZyAmJlxyXG4gICAgICAgIHR5cGVvZiByb3dzWzBdLmNvbmZpZyA9PT0gXCJvYmplY3RcIlxyXG4gICAgICA/IHJvd3NbMF0uY29uZmlnIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+XHJcbiAgICAgIDoge307XHJcbiAgICBjb25zdCBkZXNpZ24gPSBPYmplY3QuZnJvbUVudHJpZXMoXHJcbiAgICAgIE9iamVjdC5lbnRyaWVzKGRlZmF1bHRFbWFpbERlc2lnbikubWFwKChcclxuICAgICAgICBbbmFtZSwgZmFsbGJhY2tdLFxyXG4gICAgICApID0+IFtcclxuICAgICAgICBuYW1lLFxyXG4gICAgICAgIHR5cGVvZiBzdG9yZWRbbmFtZV0gPT09IFwic3RyaW5nXCJcclxuICAgICAgICAgID8gKHN0b3JlZFtuYW1lXSBhcyBzdHJpbmcpLnNsaWNlKDAsIDIwNDgpXHJcbiAgICAgICAgICA6IGZhbGxiYWNrLFxyXG4gICAgICBdKSxcclxuICAgICk7XHJcbiAgICBjb25zdCBhcHBSZXNwb25zZSA9IGF3YWl0IGZldGNoZXIoXHJcbiAgICAgIGAke3VybH0vcmVzdC92MS9hcHBfc2V0dGluZ3M/a2V5PWVxLmFwcF9kZXNpZ25fcHVibGlzaGVkJnNlbGVjdD12YWx1ZSZsaW1pdD0xYCxcclxuICAgICAge1xyXG4gICAgICAgIGhlYWRlcnM6IHsgYXBpa2V5OiBrZXksIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHtrZXl9YCB9LFxyXG4gICAgICB9LFxyXG4gICAgKTtcclxuICAgIGlmIChhcHBSZXNwb25zZS5vaykge1xyXG4gICAgICBjb25zdCBhcHBSb3dzID0gYXdhaXQgYXBwUmVzcG9uc2UuanNvbigpO1xyXG4gICAgICBjb25zdCBhcHBEZXNpZ24gPSBBcnJheS5pc0FycmF5KGFwcFJvd3MpICYmIGFwcFJvd3NbMF0/LnZhbHVlICYmXHJcbiAgICAgICAgICB0eXBlb2YgYXBwUm93c1swXS52YWx1ZSA9PT0gXCJvYmplY3RcIlxyXG4gICAgICAgID8gYXBwUm93c1swXS52YWx1ZSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPlxyXG4gICAgICAgIDoge307XHJcbiAgICAgIGNvbnN0IHRoZW1lID0gYXBwRGVzaWduW1widGhlbWVcIl0gJiYgdHlwZW9mIGFwcERlc2lnbltcInRoZW1lXCJdID09PSBcIm9iamVjdFwiXHJcbiAgICAgICAgPyBhcHBEZXNpZ25bXCJ0aGVtZVwiXSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPlxyXG4gICAgICAgIDoge307XHJcbiAgICAgIGNvbnN0IGJyYW5kID0gdGhlbWVbXCJicmFuZFwiXSAmJiB0eXBlb2YgdGhlbWVbXCJicmFuZFwiXSA9PT0gXCJvYmplY3RcIlxyXG4gICAgICAgID8gdGhlbWVbXCJicmFuZFwiXSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPlxyXG4gICAgICAgIDoge307XHJcbiAgICAgIGNvbnN0IGFwcExvZ28gPSBicmFuZFtcImxvZ29fdXJsXCJdO1xyXG4gICAgICBpZiAoXHJcbiAgICAgICAgIWRlc2lnbi5sb2dvVXJsICYmIHR5cGVvZiBhcHBMb2dvID09PSBcInN0cmluZ1wiICYmXHJcbiAgICAgICAgL15odHRwczpcXC9cXC8vaS50ZXN0KGFwcExvZ28pXHJcbiAgICAgICkgZGVzaWduLmxvZ29VcmwgPSBhcHBMb2dvLnNsaWNlKDAsIDIwNDgpO1xyXG4gICAgICBjb25zdCBhcHBOYW1lQXIgPSBicmFuZFtcIm5hbWVfYXJcIl07XHJcbiAgICAgIGNvbnN0IGFwcE5hbWVFbiA9IGJyYW5kW1wibmFtZV9lblwiXTtcclxuICAgICAgaWYgKFxyXG4gICAgICAgIGRlc2lnbi5hcHBOYW1lQXIgPT09IGRlZmF1bHRFbWFpbERlc2lnbi5hcHBOYW1lQXIgJiZcclxuICAgICAgICB0eXBlb2YgYXBwTmFtZUFyID09PSBcInN0cmluZ1wiXHJcbiAgICAgICkgZGVzaWduLmFwcE5hbWVBciA9IGFwcE5hbWVBci5zbGljZSgwLCAxODApO1xyXG4gICAgICBpZiAoXHJcbiAgICAgICAgZGVzaWduLmFwcE5hbWVFbiA9PT0gZGVmYXVsdEVtYWlsRGVzaWduLmFwcE5hbWVFbiAmJlxyXG4gICAgICAgIHR5cGVvZiBhcHBOYW1lRW4gPT09IFwic3RyaW5nXCJcclxuICAgICAgKSBkZXNpZ24uYXBwTmFtZUVuID0gYXBwTmFtZUVuLnNsaWNlKDAsIDE4MCk7XHJcbiAgICB9XHJcbiAgICByZXR1cm4gZGVzaWduO1xyXG4gIH0gY2F0Y2gge1xyXG4gICAgcmV0dXJuIGRlZmF1bHRFbWFpbERlc2lnbjtcclxuICB9XHJcbn1cclxuXHJcbmZ1bmN0aW9uIGVtYWlsU2hlbGxIdG1sKFxyXG4gIGNvbnRlbnQ6IHN0cmluZyxcclxuICBkZXNpZ246IEVtYWlsRGVzaWduLFxyXG4gIGRpcmVjdGlvbjogXCJydGxcIiB8IFwibHRyXCIsXHJcbik6IHN0cmluZyB7XHJcbiAgY29uc3Qgc2FmZUNvbG9yID0gKG5hbWU6IHN0cmluZywgZmFsbGJhY2s6IHN0cmluZykgPT5cclxuICAgIC9eI1swLTlhLWZdezZ9JC9pLnRlc3QoZGVzaWduW25hbWVdID8/IFwiXCIpID8gZGVzaWduW25hbWVdIDogZmFsbGJhY2s7XHJcbiAgY29uc3QgbG9nb1dpZHRoID0gTWF0aC5tYXgoXHJcbiAgICA0OCxcclxuICAgIE1hdGgubWluKDMyMCwgTnVtYmVyLnBhcnNlSW50KGRlc2lnbi5sb2dvV2lkdGggPz8gXCIxNjBcIikgfHwgMTYwKSxcclxuICApO1xyXG4gIGNvbnN0IHJhZGl1cyA9IE1hdGgubWF4KFxyXG4gICAgMCxcclxuICAgIE1hdGgubWluKDMyLCBOdW1iZXIucGFyc2VJbnQoZGVzaWduLmNhcmRSYWRpdXMgPz8gXCIxOFwiKSB8fCAwKSxcclxuICApO1xyXG4gIGNvbnN0IGxvZ28gPVxyXG4gICAgZGVzaWduLnNob3dMb2dvICE9PSBcImZhbHNlXCIgJiYgL15odHRwczpcXC9cXC8vaS50ZXN0KGRlc2lnbi5sb2dvVXJsID8/IFwiXCIpXHJcbiAgICAgID8gYDxpbWcgc3JjPVwiJHtcclxuICAgICAgICBlc2NhcGVBdXRoSHRtbChkZXNpZ24ubG9nb1VybClcclxuICAgICAgfVwiIGFsdD1cIlwiIHdpZHRoPVwiJHtsb2dvV2lkdGh9XCIgc3R5bGU9XCJtYXgtd2lkdGg6MTAwJTttYXgtaGVpZ2h0OjEwMHB4O2hlaWdodDphdXRvO21hcmdpbjowIGF1dG8gMThweFwiPmBcclxuICAgICAgOiBcIlwiO1xyXG4gIGNvbnN0IGFwcE5hbWUgPSBkaXJlY3Rpb24gPT09IFwicnRsXCIgPyBkZXNpZ24uYXBwTmFtZUFyIDogZGVzaWduLmFwcE5hbWVFbjtcclxuICBjb25zdCBmb290ZXIgPSAoZGlyZWN0aW9uID09PSBcInJ0bFwiID8gZGVzaWduLmZvb3RlckFyIDogZGVzaWduLmZvb3RlckVuKVxyXG4gICAgLnJlcGxhY2VBbGwoXCJ7e2FwcF9uYW1lfX1cIiwgYXBwTmFtZSk7XHJcbiAgY29uc3QgYWxpZ24gPSBkZXNpZ24ubGF5b3V0U3R5bGUgPT09IFwic2ltcGxlXCIgPyBcImxlZnRcIiA6IFwiY2VudGVyXCI7XHJcbiAgcmV0dXJuIGA8IWRvY3R5cGUgaHRtbD48aHRtbCBkaXI9XCIke2RpcmVjdGlvbn1cIj48Ym9keSBzdHlsZT1cIm1hcmdpbjowO3BhZGRpbmc6MjRweDtiYWNrZ3JvdW5kOiR7XHJcbiAgICBzYWZlQ29sb3IoXCJiYWNrZ3JvdW5kQ29sb3JcIiwgXCIjRjNGNkY1XCIpXHJcbiAgfTtmb250LWZhbWlseTpBcmlhbCxzYW5zLXNlcmlmO2NvbG9yOiR7XHJcbiAgICBzYWZlQ29sb3IoXCJ0ZXh0Q29sb3JcIiwgXCIjMTcyNTIyXCIpXHJcbiAgfVwiPjxkaXYgc3R5bGU9XCJtYXgtd2lkdGg6NTYwcHg7bWFyZ2luOmF1dG87cGFkZGluZzoyOHB4O2JhY2tncm91bmQ6JHtcclxuICAgIHNhZmVDb2xvcihcInN1cmZhY2VDb2xvclwiLCBcIiNGRkZGRkZcIilcclxuICB9O2JvcmRlci1yYWRpdXM6JHtyYWRpdXN9cHg7dGV4dC1hbGlnbjoke2FsaWdufVwiPiR7bG9nb308ZGl2IHN0eWxlPVwiY29sb3I6JHtcclxuICAgIHNhZmVDb2xvcihcInByaW1hcnlDb2xvclwiLCBcIiMwNzhBNzVcIilcclxuICB9O2ZvbnQtd2VpZ2h0OmJvbGRcIj4ke1xyXG4gICAgZXNjYXBlQXV0aEh0bWwoYXBwTmFtZSlcclxuICB9PC9kaXY+JHtjb250ZW50fTxwIHN0eWxlPVwibWFyZ2luLXRvcDoyNnB4O2NvbG9yOiM3MzgwN2Q7Zm9udC1zaXplOjEycHhcIj4ke1xyXG4gICAgZXNjYXBlQXV0aEh0bWwoZm9vdGVyKVxyXG4gIH08L3A+PC9kaXY+PC9ib2R5PjwvaHRtbD5gO1xyXG59XHJcblxyXG5mdW5jdGlvbiByZXBsYWNlVGVtcGxhdGUoXHJcbiAgdmFsdWU6IHN0cmluZyxcclxuICB2YXJpYWJsZXM6IFJlY29yZDxzdHJpbmcsIHN0cmluZz4sXHJcbik6IHN0cmluZyB7XHJcbiAgcmV0dXJuIHZhbHVlLnJlcGxhY2UoXHJcbiAgICAvXFx7XFx7KGN1c3RvbWVyX25hbWV8YXBwX25hbWV8ZW1haWx8b3RwKVxcfVxcfS9nLFxyXG4gICAgKF8sIG5hbWU6IHN0cmluZykgPT4gdmFyaWFibGVzW25hbWVdID8/IFwiXCIsXHJcbiAgKTtcclxufVxyXG5cclxuLy8vIFN1cGFiYXNlIEF1dGggU2VuZCBFbWFpbCBIb29rLiBJdHMgc2lnbmVkIHJlcXVlc3QgaXMgdmVyaWZpZWQgYmVmb3JlIGFueVxyXG4vLy8gYWRkcmVzcywgdG9rZW4gb3IgcmVkaXJlY3QgaXMgdXNlZCwgdGhlbiB0aGUgc2VydmVyIHNlbmRzIHRocm91Z2ggQnJldm8uXHJcbmV4cG9ydCBhc3luYyBmdW5jdGlvbiBoYW5kbGVBdXRoRW1haWxIb29rKFxyXG4gIHJlcTogUmVxdWVzdCxcclxuICBkZXBzOiB7XHJcbiAgICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZDtcclxuICAgIGZldGNoPzogdHlwZW9mIGZldGNoO1xyXG4gICAgdmVyaWZ5PzogKFxyXG4gICAgICBzZWNyZXQ6IHN0cmluZyxcclxuICAgICAgYm9keTogc3RyaW5nLFxyXG4gICAgICBoZWFkZXJzOiBIZWFkZXJzLFxyXG4gICAgKSA9PiBBdXRoSG9va1BheWxvYWQ7XHJcbiAgfSxcclxuKTogUHJvbWlzZTxSZXNwb25zZT4ge1xyXG4gIGlmIChyZXEubWV0aG9kICE9PSBcIlBPU1RcIikgcmV0dXJuIGZhaWwoXCJtZXRob2Rfbm90X2FsbG93ZWRcIiwgNDA1KTtcclxuICBjb25zdCBzZWNyZXQgPSBkZXBzLmVudihcIlNFTkRfRU1BSUxfSE9PS19TRUNSRVRcIikgPz8gXCJcIjtcclxuICBjb25zdCBhcGlLZXkgPSBkZXBzLmVudihcIkJSRVZPX0FQSV9LRVlcIikgPz8gXCJcIjtcclxuICBjb25zdCBmcm9tID0gZGVwcy5lbnYoXCJFTUFJTF9GUk9NXCIpID8/IFwiXCI7XHJcbiAgaWYgKCFzZWNyZXQgfHwgIWFwaUtleSB8fCAhZnJvbSkgcmV0dXJuIGZhaWwoXCJlbWFpbF9ub3RfY29uZmlndXJlZFwiLCA1MDMpO1xyXG5cclxuICBsZXQgcGF5bG9hZDogQXV0aEhvb2tQYXlsb2FkO1xyXG4gIHRyeSB7XHJcbiAgICBjb25zdCByYXcgPSBhd2FpdCByZXEudGV4dCgpO1xyXG4gICAgY29uc3QgdmVyaWZ5ID0gZGVwcy52ZXJpZnkgPz9cclxuICAgICAgKChrZXksIGJvZHksIGhlYWRlcnMpID0+XHJcbiAgICAgICAgbmV3IFdlYmhvb2soa2V5LnJlcGxhY2UoL152MSx3aHNlY18vLCBcIlwiKSlcclxuICAgICAgICAgIC52ZXJpZnkoYm9keSwgT2JqZWN0LmZyb21FbnRyaWVzKGhlYWRlcnMpKSBhcyBBdXRoSG9va1BheWxvYWQpO1xyXG4gICAgcGF5bG9hZCA9IHZlcmlmeShzZWNyZXQsIHJhdywgcmVxLmhlYWRlcnMpO1xyXG4gIH0gY2F0Y2gge1xyXG4gICAgcmV0dXJuIGZhaWwoXCJ1bmF1dGhvcml6ZWRcIiwgNDAxKTtcclxuICB9XHJcblxyXG4gIGNvbnN0IGFjdGlvbiA9IHBheWxvYWQuZW1haWxfZGF0YT8uZW1haWxfYWN0aW9uX3R5cGUgPz8gXCJcIjtcclxuICBjb25zdCBmZXRjaGVyID0gZGVwcy5mZXRjaCA/PyBmZXRjaDtcclxuICBjb25zdCBkZXNpZ24gPSBhd2FpdCByZWFkRW1haWxEZXNpZ24oZGVwcy5lbnYsIGZldGNoZXIpO1xyXG4gIGNvbnN0IGxhbmd1YWdlID0gU3RyaW5nKFxyXG4gICAgcGF5bG9hZC51c2VyPy51c2VyX21ldGFkYXRhPy5bXCJsYW5ndWFnZVwiXSA/P1xyXG4gICAgICBwYXlsb2FkLnVzZXI/LnVzZXJfbWV0YWRhdGE/LltcImxvY2FsZVwiXSA/PyBcImFyXCIsXHJcbiAgKS50b0xvd2VyQ2FzZSgpO1xyXG4gIGNvbnN0IGFyYWJpYyA9IGxhbmd1YWdlLnN0YXJ0c1dpdGgoXCJhclwiKTtcclxuICBsZXQgdGVtcGxhdGUgPSBhdXRoRW1haWxUZW1wbGF0ZXNbYWN0aW9uXTtcclxuICBpZiAoYWN0aW9uID09PSBcInNpZ251cFwiKSB7XHJcbiAgICB0ZW1wbGF0ZSA9IHtcclxuICAgICAgc3ViamVjdDogYXJhYmljID8gZGVzaWduLnNpZ251cFN1YmplY3RBciA6IGRlc2lnbi5zaWdudXBTdWJqZWN0RW4sXHJcbiAgICAgIHRpdGxlOiBhcmFiaWMgPyBkZXNpZ24uc2lnbnVwVGl0bGVBciA6IGRlc2lnbi5zaWdudXBUaXRsZUVuLFxyXG4gICAgICB0ZXh0OiBhcmFiaWMgPyBkZXNpZ24uc2lnbnVwQm9keUFyIDogZGVzaWduLnNpZ251cEJvZHlFbixcclxuICAgIH07XHJcbiAgfVxyXG4gIGNvbnN0IGFkZHJlc3MgPSBwYXlsb2FkLnVzZXI/LmVtYWlsPy50cmltKCkgPz8gXCJcIjtcclxuICBjb25zdCB0b2tlbiA9IHBheWxvYWQuZW1haWxfZGF0YT8udG9rZW4gPz8gXCJcIjtcclxuICBjb25zdCB0b2tlbkhhc2ggPSBwYXlsb2FkLmVtYWlsX2RhdGE/LnRva2VuX2hhc2ggPz8gXCJcIjtcclxuICBpZiAoIXRlbXBsYXRlIHx8ICFhZGRyZXNzIHx8ICF0b2tlbiB8fCAhdG9rZW5IYXNoKSB7XHJcbiAgICByZXR1cm4gZmFpbChcImludmFsaWRfYXV0aF9lbWFpbF9wYXlsb2FkXCIsIDQwMCk7XHJcbiAgfVxyXG4gIGNvbnN0IGN1c3RvbWVyTmFtZSA9IFN0cmluZyhcclxuICAgIHBheWxvYWQudXNlcj8udXNlcl9tZXRhZGF0YT8uW1wiZnVsbF9uYW1lXCJdID8/XHJcbiAgICAgIHBheWxvYWQudXNlcj8udXNlcl9tZXRhZGF0YT8uW1wibmFtZVwiXSA/PyBcIlwiLFxyXG4gICkuc2xpY2UoMCwgMTYwKTtcclxuICBjb25zdCBhcHBOYW1lID0gYXJhYmljID8gZGVzaWduLmFwcE5hbWVBciA6IGRlc2lnbi5hcHBOYW1lRW47XHJcbiAgY29uc3QgdmFyaWFibGVzID0ge1xyXG4gICAgY3VzdG9tZXJfbmFtZTogY3VzdG9tZXJOYW1lLFxyXG4gICAgYXBwX25hbWU6IGFwcE5hbWUsXHJcbiAgICBlbWFpbDogYWRkcmVzcyxcclxuICAgIG90cDogdG9rZW4sXHJcbiAgfTtcclxuICB0ZW1wbGF0ZSA9IHtcclxuICAgIHN1YmplY3Q6IHJlcGxhY2VUZW1wbGF0ZSh0ZW1wbGF0ZS5zdWJqZWN0LCB2YXJpYWJsZXMpLFxyXG4gICAgdGl0bGU6IHJlcGxhY2VUZW1wbGF0ZSh0ZW1wbGF0ZS50aXRsZSwgdmFyaWFibGVzKSxcclxuICAgIHRleHQ6IHJlcGxhY2VUZW1wbGF0ZSh0ZW1wbGF0ZS50ZXh0LCB2YXJpYWJsZXMpLFxyXG4gIH07XHJcbiAgY29uc3Qgb3RwTGFiZWwgPSBhcmFiaWNcclxuICAgID8gZGVzaWduLm90cExhYmVsQXIgPz8gXCJcXHV7NjMxfVxcdXs2NDV9XFx1ezYzMn1cXHV7MjB9XFx1ezYyN31cXHV7NjQ0fVxcdXs2MmF9XFx1ezYyZH1cXHV7NjQyfVxcdXs2NDJ9XCJcclxuICAgIDogZGVzaWduLm90cExhYmVsRW4gPz8gXCJWZXJpZmljYXRpb24gY29kZVwiO1xyXG4gIGNvbnN0IHJlZGlyZWN0ID0gcGF5bG9hZC5lbWFpbF9kYXRhPy5yZWRpcmVjdF90byB8fFxyXG4gICAgcGF5bG9hZC5lbWFpbF9kYXRhPy5zaXRlX3VybCB8fCBcIlwiO1xyXG4gIGNvbnN0IGxpbmsgPSBhY3Rpb24gIT09IFwic2lnbnVwXCIgJiYgcmVkaXJlY3RcclxuICAgID8gYCR7cmVkaXJlY3R9JHtyZWRpcmVjdC5pbmNsdWRlcyhcIj9cIikgPyBcIiZcIiA6IFwiP1wifXRva2VuX2hhc2g9JHtcclxuICAgICAgZW5jb2RlVVJJQ29tcG9uZW50KHRva2VuSGFzaClcclxuICAgIH0mdHlwZT0ke2VuY29kZVVSSUNvbXBvbmVudChhY3Rpb24pfWBcclxuICAgIDogXCJcIjtcclxuICBjb25zdCByZXN1bHQgPSBhd2FpdCBzZW5kRW1haWwoYXBpS2V5LCB7XHJcbiAgICBmcm9tLFxyXG4gICAgdG86IGFkZHJlc3MsXHJcbiAgICBzdWJqZWN0OiB0ZW1wbGF0ZS5zdWJqZWN0LFxyXG4gICAgdGV4dDogYCR7dGVtcGxhdGUudGl0bGV9XFxuXFxuJHt0ZW1wbGF0ZS50ZXh0fVxcblxcbiR7dG9rZW59JHtcclxuICAgICAgbGluayA/IGBcXG5cXG4ke2xpbmt9YCA6IFwiXCJcclxuICAgIH1gLFxyXG4gICAgaHRtbDogZW1haWxTaGVsbEh0bWwoXHJcbiAgICAgIGA8aDE+JHtlc2NhcGVBdXRoSHRtbCh0ZW1wbGF0ZS50aXRsZSl9PC9oMT48cD4ke1xyXG4gICAgICAgIGVzY2FwZUF1dGhIdG1sKHRlbXBsYXRlLnRleHQpXHJcbiAgICAgIH08L3A+JHtcclxuICAgICAgICB0ZW1wbGF0ZS50ZXh0LmluY2x1ZGVzKHRva2VuKVxyXG4gICAgICAgICAgPyBcIlwiXHJcbiAgICAgICAgICA6IGA8cCBzdHlsZT1cImZvbnQtc2l6ZToxNHB4XCI+JHtcclxuICAgICAgICAgICAgZXNjYXBlQXV0aEh0bWwob3RwTGFiZWwpXHJcbiAgICAgICAgICB9PC9wPjxwIHN0eWxlPVwiZm9udC1zaXplOjMycHg7bGV0dGVyLXNwYWNpbmc6OHB4O2ZvbnQtd2VpZ2h0OmJvbGQ7Y29sb3I6JHtcclxuICAgICAgICAgICAgL14jWzAtOWEtZl17Nn0kL2kudGVzdChkZXNpZ24ub3RwQ29kZUNvbG9yID8/IFwiXCIpXHJcbiAgICAgICAgICAgICAgPyBkZXNpZ24ub3RwQ29kZUNvbG9yXHJcbiAgICAgICAgICAgICAgOiBcIiMwNzhBNzVcIlxyXG4gICAgICAgICAgfVwiPiR7ZXNjYXBlQXV0aEh0bWwodG9rZW4pfTwvcD5gXHJcbiAgICAgIH0ke2xpbmsgPyBgPHA+PGEgaHJlZj1cIiR7ZXNjYXBlQXV0aEh0bWwobGluayl9XCI+T3BlbiBsaW5rPC9hPjwvcD5gIDogXCJcIn1gLFxyXG4gICAgICBkZXNpZ24sXHJcbiAgICAgIGFyYWJpYyA/IFwicnRsXCIgOiBcImx0clwiLFxyXG4gICAgKSxcclxuICAgIHJlcGx5VG86IGRlcHMuZW52KFwiRU1BSUxfUkVQTFlfVE9cIikgPz8gbnVsbCxcclxuICB9LCBmZXRjaGVyKTtcclxuICByZXR1cm4gcmVzdWx0Lm9rXHJcbiAgICA/IG5ldyBSZXNwb25zZShcInt9XCIsIHtcclxuICAgICAgc3RhdHVzOiAyMDAsXHJcbiAgICAgIGhlYWRlcnM6IHsgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIgfSxcclxuICAgIH0pXHJcbiAgICA6IGZhaWwoXCJlbWFpbF9kZWxpdmVyeV9mYWlsZWRcIiwgNTAyKTtcclxufVxyXG5cclxudHlwZSBJbnZpdGF0aW9uUnBjUmVzdWx0ID0ge1xyXG4gIG9rPzogYm9vbGVhbjtcclxuICByZWFzb24/OiBzdHJpbmc7XHJcbiAgaW52aXRhdGlvbl9pZD86IHN0cmluZztcclxuICB0b2tlbj86IHN0cmluZztcclxuICBlbWFpbD86IHN0cmluZztcclxuICBmdWxsX25hbWU/OiBzdHJpbmc7XHJcbiAgcm9sZV9jb2RlPzogc3RyaW5nO1xyXG4gIGJyYW5jaF9pZD86IHN0cmluZyB8IG51bGw7XHJcbiAgZXhwaXJlc19hdD86IHN0cmluZztcclxufTtcclxuXHJcbmV4cG9ydCB0eXBlIEludml0YXRpb25FbWFpbERlcHMgPSB7XHJcbiAgZW52OiAobmFtZTogc3RyaW5nKSA9PiBzdHJpbmcgfCB1bmRlZmluZWQ7XHJcbiAgZmV0Y2g/OiB0eXBlb2YgZmV0Y2g7XHJcbiAgc2VuZD86IChhcGlLZXk6IHN0cmluZywgZW1haWw6IFJlc2VuZEVtYWlsKSA9PiBQcm9taXNlPFJlc2VuZFJlc3VsdD47XHJcbn07XHJcblxyXG5jb25zdCBpbnZpdGF0aW9uUmVhc29ucyA9IG5ldyBTZXQoW1xyXG4gIFwiaW52YWxpZF9lbWFpbFwiLFxyXG4gIFwiaW52YWxpZF9uYW1lXCIsXHJcbiAgXCJ1bmtub3duX3JvbGVcIixcclxuICBcIm93bmVyX29ubHlcIixcclxuICBcIm5vdF95b3VyX2JyYW5jaFwiLFxyXG4gIFwidW5rbm93bl9icmFuY2hcIixcclxuICBcImFscmVhZHlfaW52aXRlZFwiLFxyXG4gIFwiYWxyZWFkeV9zdGFmZlwiLFxyXG5dKTtcclxuY29uc3QgaW52aXRhdGlvblRva2VuUGF0dGVybiA9XHJcbiAgL15bMC05YS1mXXs4fS1bMC05YS1mXXs0fS1bMC05YS1mXXs0fS1bMC05YS1mXXs0fS1bMC05YS1mXXsxMn0kL2k7XHJcblxyXG5hc3luYyBmdW5jdGlvbiBicmV2b0RlbGl2ZXJ5RXZlbnQoXHJcbiAgYXBpS2V5OiBzdHJpbmcsXHJcbiAgbWVzc2FnZUlkOiBzdHJpbmcsXHJcbiAgZmV0Y2hlcjogdHlwZW9mIGZldGNoLFxyXG4pOiBQcm9taXNlPHsgZXZlbnQ6IHN0cmluZzsgcmVhc29uOiBzdHJpbmcgfCBudWxsIH0gfCBudWxsPiB7XHJcbiAgY29uc3QgdXJsID0gbmV3IFVSTChcImh0dHBzOi8vYXBpLmJyZXZvLmNvbS92My9zbXRwL3N0YXRpc3RpY3MvZXZlbnRzXCIpO1xyXG4gIHVybC5zZWFyY2hQYXJhbXMuc2V0KFwibWVzc2FnZUlkXCIsIG1lc3NhZ2VJZCk7XHJcbiAgdXJsLnNlYXJjaFBhcmFtcy5zZXQoXCJkYXlzXCIsIFwiMVwiKTtcclxuICB1cmwuc2VhcmNoUGFyYW1zLnNldChcImxpbWl0XCIsIFwiMTBcIik7XHJcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBmZXRjaGVyKHVybCwgeyBoZWFkZXJzOiB7IFwiYXBpLWtleVwiOiBhcGlLZXkgfSB9KTtcclxuICBpZiAoIXJlc3BvbnNlLm9rKSByZXR1cm4gbnVsbDtcclxuICBjb25zdCBwYXlsb2FkID0gYXdhaXQgcmVzcG9uc2UuanNvbigpO1xyXG4gIGlmICghQXJyYXkuaXNBcnJheShwYXlsb2FkPy5ldmVudHMpKSByZXR1cm4gbnVsbDtcclxuICBjb25zdCBtYXRjaGluZyA9IHBheWxvYWQuZXZlbnRzLmZpbmQoXHJcbiAgICAoZXZlbnQ6IGFueSkgPT4gZXZlbnQ/Lm1lc3NhZ2VJZCA9PT0gbWVzc2FnZUlkICYmIHR5cGVvZiBldmVudD8uZXZlbnQgPT09IFwic3RyaW5nXCIsXHJcbiAgKTtcclxuICBpZiAoIW1hdGNoaW5nKSByZXR1cm4gbnVsbDtcclxuICBjb25zdCByZWFzb24gPSB0eXBlb2YgbWF0Y2hpbmcucmVhc29uID09PSBcInN0cmluZ1wiXHJcbiAgICA/IG1hdGNoaW5nLnJlYXNvblxyXG4gICAgICAgIC5zcGxpdCgvXFxzKy8pXHJcbiAgICAgICAgLm1hcCgocGFydDogc3RyaW5nKSA9PiBwYXJ0LmluY2x1ZGVzKFwiQFwiKSA/IFwiW2FkZHJlc3NdXCIgOiBwYXJ0KVxyXG4gICAgICAgIC5qb2luKFwiIFwiKVxyXG4gICAgICAgIC5zbGljZSgwLCAxODApXHJcbiAgICA6IG51bGw7XHJcbiAgcmV0dXJuIHsgZXZlbnQ6IG1hdGNoaW5nLmV2ZW50LCByZWFzb24gfTtcclxufVxyXG5cclxuYXN5bmMgZnVuY3Rpb24gd2FpdEZvckJyZXZvRGVsaXZlcnlFdmVudChcclxuICBhcGlLZXk6IHN0cmluZyxcclxuICBtZXNzYWdlSWQ6IHN0cmluZyxcclxuICBmZXRjaGVyOiB0eXBlb2YgZmV0Y2gsXHJcbik6IFByb21pc2U8eyBldmVudDogc3RyaW5nOyByZWFzb246IHN0cmluZyB8IG51bGwgfSB8IG51bGw+IHtcclxuICBmb3IgKGxldCBhdHRlbXB0ID0gMDsgYXR0ZW1wdCA8IDM7IGF0dGVtcHQrKykge1xyXG4gICAgdHJ5IHtcclxuICAgICAgY29uc3QgcmVzdWx0ID0gYXdhaXQgYnJldm9EZWxpdmVyeUV2ZW50KGFwaUtleSwgbWVzc2FnZUlkLCBmZXRjaGVyKTtcclxuICAgICAgaWYgKHJlc3VsdCkgcmV0dXJuIHJlc3VsdDtcclxuICAgIH0gY2F0Y2gge1xyXG4gICAgICAvLyBUaGUgbWVzc2FnZSBzZW5kIGhhcyBhbHJlYWR5IHN1Y2NlZWRlZDsgZGVsaXZlcnkgZGlhZ25vc3RpY3MgYXJlIGJlc3QgZWZmb3J0LlxyXG4gICAgfVxyXG4gICAgaWYgKGF0dGVtcHQgPCAyKSBhd2FpdCBuZXcgUHJvbWlzZSgocmVzb2x2ZSkgPT4gc2V0VGltZW91dChyZXNvbHZlLCAxNTAwKSk7XHJcbiAgfVxyXG4gIHJldHVybiBudWxsO1xyXG59XHJcblxyXG5mdW5jdGlvbiBpbnZpdGF0aW9uUHVibGlzaGFibGVLZXkoXHJcbiAgZW52OiAobmFtZTogc3RyaW5nKSA9PiBzdHJpbmcgfCB1bmRlZmluZWQsXHJcbik6IHN0cmluZyB7XHJcbiAgY29uc3QgZGlyZWN0ID0gZW52KFwiU1VQQUJBU0VfUFVCTElTSEFCTEVfS0VZXCIpID8/IGVudihcIlNVUEFCQVNFX0FOT05fS0VZXCIpO1xyXG4gIGlmIChkaXJlY3QpIHJldHVybiBkaXJlY3Q7XHJcbiAgdHJ5IHtcclxuICAgIGNvbnN0IGtleXMgPSBKU09OLnBhcnNlKGVudihcIlNVUEFCQVNFX1BVQkxJU0hBQkxFX0tFWVNcIikgPz8gXCJ7fVwiKTtcclxuICAgIHJldHVybiB0eXBlb2Yga2V5cy5kZWZhdWx0ID09PSBcInN0cmluZ1wiID8ga2V5cy5kZWZhdWx0IDogXCJcIjtcclxuICB9IGNhdGNoIHtcclxuICAgIHJldHVybiBcIlwiO1xyXG4gIH1cclxufVxyXG5cclxuY29uc3QgY2Fub25pY2FsQWRtaW5BcHBVcmwgPSBcImh0dHBzOi8vYWhtZWRzaG9rcnk3LmdpdGh1Yi5pby9jb2ZlZS1yZXN0dXJhbnQtbmV3LWFwcC9hZG1pbi9cIjtcclxuZnVuY3Rpb24gaW52aXRhdGlvbkJhc2VVcmwodmFsdWU6IHN0cmluZyB8IHVuZGVmaW5lZCk6IFVSTCB8IG51bGwge1xyXG4gIGlmICghdmFsdWUpIHJldHVybiBudWxsO1xyXG4gIHRyeSB7XHJcbiAgICBjb25zdCB1cmwgPSBuZXcgVVJMKHZhbHVlKTtcclxuICAgIGlmIChcclxuICAgICAgdXJsLnByb3RvY29sICE9PSBcImh0dHBzOlwiIHx8IHVybC51c2VybmFtZSB8fCB1cmwucGFzc3dvcmQgfHxcclxuICAgICAgdXJsLnNlYXJjaCB8fCB1cmwuaGFzaCB8fCB1cmwuc2VhcmNoUGFyYW1zLmhhcyhcImludml0ZVwiKVxyXG4gICAgKSByZXR1cm4gbnVsbDtcclxuICAgIHJldHVybiB1cmw7XHJcbiAgfSBjYXRjaCB7XHJcbiAgICByZXR1cm4gbnVsbDtcclxuICB9XHJcbn1cclxuXHJcbmZ1bmN0aW9uIGludml0YXRpb25MaW5rKGJhc2U6IFVSTCwgdG9rZW46IHN0cmluZyk6IHN0cmluZyB7XHJcbiAgY29uc3QgdXJsID0gbmV3IFVSTChiYXNlLnRvU3RyaW5nKCkpO1xyXG4gIHVybC5zZWFyY2hQYXJhbXMuc2V0KFwiaW52aXRlXCIsIHRva2VuKTtcclxuICByZXR1cm4gdXJsLnRvU3RyaW5nKCk7XHJcbn1cclxuXHJcbmZ1bmN0aW9uIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShyZWFzb246IHN0cmluZyk6IFJlc3BvbnNlIHtcclxuICByZXR1cm4ganNvblJlc3BvbnNlKFxyXG4gICAgeyBvazogZmFsc2UsIHJlYXNvbiB9LFxyXG4gICAgcmVhc29uID09PSBcInVuYXV0aG9yaXplZFwiID8gNDAxIDogMjAwLFxyXG4gICAgaW52aXRhdGlvbkNvcnNIZWFkZXJzKCksXHJcbiAgKTtcclxufVxyXG5cclxuLy8vIENyZWF0ZXMgYW4gaW52aXRhdGlvbiB0aHJvdWdoIHRoZSBjYWxsZXIncyBvd24gcGVybWlzc2lvbi1jaGVja2VkIFJQQywgdGhlblxyXG4vLy8gc2VuZHMgdGhlIG9uZS10aW1lIGxpbmsgc2VydmVyLXNpZGUuIFRoZSBzZXJ2aWNlIHJvbGUgaXMgbmV2ZXIgcmV0dXJuZWQgdG9cclxuLy8vIG9yIHVzZWQgb24gYmVoYWxmIG9mIHRoZSBjYWxsZXIgZm9yIHRoZSBpbnZpdGF0aW9uIFJQQy5cclxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGhhbmRsZUludml0YXRpb25SZXF1ZXN0KFxyXG4gIHJlcTogUmVxdWVzdCxcclxuICBkZXBzOiBJbnZpdGF0aW9uRW1haWxEZXBzID0geyBlbnY6IChuYW1lKSA9PiBEZW5vLmVudi5nZXQobmFtZSkgfSxcclxuKTogUHJvbWlzZTxSZXNwb25zZT4ge1xyXG4gIGlmIChyZXEubWV0aG9kID09PSBcIk9QVElPTlNcIikge1xyXG4gICAgcmV0dXJuIG5ldyBSZXNwb25zZShcIm9rXCIsIHsgaGVhZGVyczogaW52aXRhdGlvbkNvcnNIZWFkZXJzKCkgfSk7XHJcbiAgfVxyXG4gIGlmIChyZXEubWV0aG9kICE9PSBcIlBPU1RcIikgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcIm1ldGhvZF9ub3RfYWxsb3dlZFwiKTtcclxuXHJcbiAgY29uc3QgZW52ID0gZGVwcy5lbnY7XHJcbiAgY29uc3Qgc3VwYWJhc2VVcmwgPSBlbnYoXCJTVVBBQkFTRV9VUkxcIik/LnJlcGxhY2UoL1xcLyQvLCBcIlwiKSA/PyBcIlwiO1xyXG4gIGNvbnN0IGFwaUtleSA9IGludml0YXRpb25QdWJsaXNoYWJsZUtleShlbnYpO1xyXG4gIGNvbnN0IHJlc2VuZEtleSA9IGVudihcIlJFU0VORF9BUElfS0VZXCIpID8/IFwiXCI7XHJcbiAgY29uc3QgYnJldm9LZXkgPSBlbnYoXCJCUkVWT19BUElfS0VZXCIpID8/IFwiXCI7XHJcbiAgY29uc3QgZnJvbSA9IGVudihcIkVNQUlMX0ZST01cIikgPz8gXCJcIjtcclxuICBpZiAoIXN1cGFiYXNlVXJsIHx8ICFhcGlLZXkgfHwgKCFyZXNlbmRLZXkgJiYgIWJyZXZvS2V5KSB8fCAhZnJvbSkge1xyXG4gICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcImVtYWlsX25vdF9jb25maWd1cmVkXCIpO1xyXG4gIH1cclxuXHJcbiAgY29uc3QgYWNjZXNzVG9rZW4gPSByZXEuaGVhZGVycy5nZXQoXCJBdXRob3JpemF0aW9uXCIpPy5tYXRjaChcclxuICAgIC9eQmVhcmVyXFxzKyguKykkL2ksXHJcbiAgKT8uWzFdO1xyXG4gIGlmICghYWNjZXNzVG9rZW4pIHJldHVybiBzYWZlSW52aXRhdGlvbkZhaWx1cmUoXCJ1bmF1dGhvcml6ZWRcIik7XHJcblxyXG4gIGxldCBib2R5OiBhbnk7XHJcbiAgdHJ5IHtcclxuICAgIGJvZHkgPSBhd2FpdCByZXEuanNvbigpO1xyXG4gIH0gY2F0Y2gge1xyXG4gICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcImludmFsaWRfcGF5bG9hZFwiKTtcclxuICB9XHJcbiAgaWYgKFxyXG4gICAgIWJvZHkgfHwgdHlwZW9mIGJvZHkuZW1haWwgIT09IFwic3RyaW5nXCIgfHxcclxuICAgIHR5cGVvZiBib2R5LmZ1bGxfbmFtZSAhPT0gXCJzdHJpbmdcIiB8fFxyXG4gICAgdHlwZW9mIGJvZHkucm9sZV9jb2RlICE9PSBcInN0cmluZ1wiIHx8XHJcbiAgICAoYm9keS5icmFuY2hfaWQgIT09IG51bGwgJiYgYm9keS5icmFuY2hfaWQgIT09IHVuZGVmaW5lZCAmJlxyXG4gICAgICB0eXBlb2YgYm9keS5icmFuY2hfaWQgIT09IFwic3RyaW5nXCIpXHJcbiAgKSB7XHJcbiAgICByZXR1cm4gc2FmZUludml0YXRpb25GYWlsdXJlKFwiaW52YWxpZF9wYXlsb2FkXCIpO1xyXG4gIH1cclxuXHJcbiAgLy8gS2VlcCB0aGUgZGVwbG95ZWQgYXBwJ3Mgc3VicGF0aCAoR2l0SHViIFBhZ2VzIGhvc3RzIGl0IGJlbG93IC9hZG1pbi8pLlxyXG4gIC8vIEFjY2VwdCBhIGNsaWVudCBVUkwgb25seSB3aGVuIGl0cyBob3N0IG1hdGNoZXMgdGhlIGJyb3dzZXIgT3JpZ2luOyBuYXRpdmVcclxuICAvLyBidWlsZHMgdXNlIHRoZSBleHBsaWNpdCBIVFRQUyBBRE1JTl9BUFBfVVJMIHNlY3JldC5cclxuICBjb25zdCBvcmlnaW5VcmwgPSBpbnZpdGF0aW9uQmFzZVVybChyZXEuaGVhZGVycy5nZXQoXCJvcmlnaW5cIikgPz8gdW5kZWZpbmVkKTtcclxuICBjb25zdCByZXF1ZXN0ZWRBcHBVcmwgPSBpbnZpdGF0aW9uQmFzZVVybChib2R5LmFwcGxpY2F0aW9uX3VybCk7XHJcbiAgY29uc3Qgc2FtZU9yaWdpbkFwcFVybCA9IHJlcXVlc3RlZEFwcFVybCAmJiBvcmlnaW5VcmwgJiZcclxuICAgICAgcmVxdWVzdGVkQXBwVXJsLmhvc3QgPT09IG9yaWdpblVybC5ob3N0XHJcbiAgICA/IHJlcXVlc3RlZEFwcFVybFxyXG4gICAgOiBudWxsO1xyXG4gIGNvbnN0IGFwcFVybCA9IGludml0YXRpb25CYXNlVXJsKGVudihcIkFETUlOX0FQUF9VUkxcIikpID8/XHJcbiAgICBzYW1lT3JpZ2luQXBwVXJsID8/XHJcbiAgICBpbnZpdGF0aW9uQmFzZVVybChyZXEuaGVhZGVycy5nZXQoXCJyZWZlcmVyXCIpID8/IHVuZGVmaW5lZCkgPz8gb3JpZ2luVXJsID8/XHJcbiAgICBpbnZpdGF0aW9uQmFzZVVybChjYW5vbmljYWxBZG1pbkFwcFVybCk7XHJcbiAgaWYgKCFhcHBVcmwpIHJldHVybiBzYWZlSW52aXRhdGlvbkZhaWx1cmUoXCJlbWFpbF9ub3RfY29uZmlndXJlZFwiKTtcclxuXHJcbiAgY29uc3QgZmV0Y2hlciA9IGRlcHMuZmV0Y2ggPz8gZmV0Y2g7XHJcbiAgdHJ5IHtcclxuICAgIGNvbnN0IGF1dGhSZXNwb25zZSA9IGF3YWl0IGZldGNoZXIoYCR7c3VwYWJhc2VVcmx9L2F1dGgvdjEvdXNlcmAsIHtcclxuICAgICAgaGVhZGVyczogeyBhcGlrZXk6IGFwaUtleSwgQXV0aG9yaXphdGlvbjogYEJlYXJlciAke2FjY2Vzc1Rva2VufWAgfSxcclxuICAgIH0pO1xyXG4gICAgaWYgKCFhdXRoUmVzcG9uc2Uub2spIHJldHVybiBzYWZlSW52aXRhdGlvbkZhaWx1cmUoXCJ1bmF1dGhvcml6ZWRcIik7XHJcblxyXG4gICAgLy8gUHJlc2VydmUgY2FsbGVyIGlkZW50aXR5IGFuZCBSTFMvcGVybWlzc2lvbiBlbmZvcmNlbWVudC4gTmV2ZXIgc3Vic3RpdHV0ZVxyXG4gICAgLy8gdGhlIHNlcnZpY2Ugcm9sZSBmb3IgdGhpcyBSUEMsIGV2ZW4gdGhvdWdoIHRoZSBtYWlsZXIgbmVlZHMgaXQgbGF0ZXIuXHJcbiAgICBjb25zdCBycGNSZXNwb25zZSA9IGF3YWl0IGZldGNoZXIoXHJcbiAgICAgIGAke3N1cGFiYXNlVXJsfS9yZXN0L3YxL3JwYy9hZG1pbl9pbnZpdGVfc3RhZmZgLFxyXG4gICAgICB7XHJcbiAgICAgICAgbWV0aG9kOiBcIlBPU1RcIixcclxuICAgICAgICBoZWFkZXJzOiB7XHJcbiAgICAgICAgICBhcGlrZXk6IGFwaUtleSxcclxuICAgICAgICAgIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHthY2Nlc3NUb2tlbn1gLFxyXG4gICAgICAgICAgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIsXHJcbiAgICAgICAgfSxcclxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XHJcbiAgICAgICAgICBwX2VtYWlsOiBib2R5LmVtYWlsLFxyXG4gICAgICAgICAgcF9mdWxsX25hbWU6IGJvZHkuZnVsbF9uYW1lLFxyXG4gICAgICAgICAgcF9yb2xlX2NvZGU6IGJvZHkucm9sZV9jb2RlLFxyXG4gICAgICAgICAgcF9icmFuY2hfaWQ6IGJvZHkuYnJhbmNoX2lkID8/IG51bGwsXHJcbiAgICAgICAgfSksXHJcbiAgICAgIH0sXHJcbiAgICApO1xyXG4gICAgaWYgKCFycGNSZXNwb25zZS5vaykge1xyXG4gICAgICBpZiAocnBjUmVzcG9uc2Uuc3RhdHVzID09PSA0MDEgfHwgcnBjUmVzcG9uc2Uuc3RhdHVzID09PSA0MDMpIHtcclxuICAgICAgICByZXR1cm4gc2FmZUludml0YXRpb25GYWlsdXJlKFwicGVybWlzc2lvbl9kZW5pZWRcIik7XHJcbiAgICAgIH1cclxuICAgICAgLy8gUG9zdGdSRVNUIGNvbW1vbmx5IHJlcG9ydHMgU0VDVVJJVFkgREVGSU5FUiBhdXRob3JpemF0aW9uIGZhaWx1cmVzIGFzXHJcbiAgICAgIC8vIEhUVFAgNDAwIHdpdGggU1FMU1RBVEUgNDI1MDEuIFJlYWQgb25seSB0aGUgY29kZTsgbmV2ZXIgZXhwb3NlIGRldGFpbHMuXHJcbiAgICAgIHRyeSB7XHJcbiAgICAgICAgY29uc3QgZXJyb3IgPSBhd2FpdCBycGNSZXNwb25zZS5qc29uKCk7XHJcbiAgICAgICAgaWYgKGVycm9yPy5jb2RlID09PSBcIjQyNTAxXCIpIHtcclxuICAgICAgICAgIHJldHVybiBzYWZlSW52aXRhdGlvbkZhaWx1cmUoXCJwZXJtaXNzaW9uX2RlbmllZFwiKTtcclxuICAgICAgICB9XHJcbiAgICAgIH0gY2F0Y2gge1xyXG4gICAgICAgIC8vIEtlZXAgYWxsIG90aGVyIGJhY2tlbmQgcmVzcG9uc2UgYm9kaWVzIHByaXZhdGUuXHJcbiAgICAgIH1cclxuICAgICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcImZhaWxlZFwiKTtcclxuICAgIH1cclxuXHJcbiAgICBsZXQgaW52aXRhdGlvbiA9IGF3YWl0IHJwY1Jlc3BvbnNlLmpzb24oKSBhcyBJbnZpdGF0aW9uUnBjUmVzdWx0O1xyXG4gICAgaWYgKGludml0YXRpb24ub2sgIT09IHRydWUgJiYgaW52aXRhdGlvbi5yZWFzb24gPT09IFwiYWxyZWFkeV9pbnZpdGVkXCIpIHtcclxuICAgICAgY29uc3QgcmVzZW5kUmVzcG9uc2UgPSBhd2FpdCBmZXRjaGVyKFxyXG4gICAgICAgIGAke3N1cGFiYXNlVXJsfS9yZXN0L3YxL3JwYy9hZG1pbl9yZXNlbmRfc3RhZmZfaW52aXRhdGlvbmAsXHJcbiAgICAgICAge1xyXG4gICAgICAgICAgbWV0aG9kOiBcIlBPU1RcIixcclxuICAgICAgICAgIGhlYWRlcnM6IHtcclxuICAgICAgICAgICAgYXBpa2V5OiBhcGlLZXksXHJcbiAgICAgICAgICAgIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHthY2Nlc3NUb2tlbn1gLFxyXG4gICAgICAgICAgICBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIixcclxuICAgICAgICAgIH0sXHJcbiAgICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IHBfZW1haWw6IGJvZHkuZW1haWwgfSksXHJcbiAgICAgICAgfSxcclxuICAgICAgKTtcclxuICAgICAgaWYgKCFyZXNlbmRSZXNwb25zZS5vaykge1xyXG4gICAgICAgIGlmIChyZXNlbmRSZXNwb25zZS5zdGF0dXMgPT09IDQwMSB8fCByZXNlbmRSZXNwb25zZS5zdGF0dXMgPT09IDQwMykge1xyXG4gICAgICAgICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcInBlcm1pc3Npb25fZGVuaWVkXCIpO1xyXG4gICAgICAgIH1cclxuICAgICAgICByZXR1cm4gc2FmZUludml0YXRpb25GYWlsdXJlKFwiZmFpbGVkXCIpO1xyXG4gICAgICB9XHJcbiAgICAgIGludml0YXRpb24gPSBhd2FpdCByZXNlbmRSZXNwb25zZS5qc29uKCkgYXMgSW52aXRhdGlvblJwY1Jlc3VsdDtcclxuICAgIH1cclxuICAgIGlmIChpbnZpdGF0aW9uLm9rICE9PSB0cnVlKSB7XHJcbiAgICAgIGNvbnN0IHJlYXNvbiA9IHR5cGVvZiBpbnZpdGF0aW9uLnJlYXNvbiA9PT0gXCJzdHJpbmdcIiAmJlxyXG4gICAgICAgICAgaW52aXRhdGlvblJlYXNvbnMuaGFzKGludml0YXRpb24ucmVhc29uKVxyXG4gICAgICAgID8gaW52aXRhdGlvbi5yZWFzb25cclxuICAgICAgICA6IFwiZmFpbGVkXCI7XHJcbiAgICAgIHJldHVybiBqc29uUmVzcG9uc2UoXHJcbiAgICAgICAgeyBvazogZmFsc2UsIHJlYXNvbiwgaW52aXRhdGlvbl9pZDogaW52aXRhdGlvbi5pbnZpdGF0aW9uX2lkID8/IG51bGwgfSxcclxuICAgICAgICAyMDAsXHJcbiAgICAgICAgaW52aXRhdGlvbkNvcnNIZWFkZXJzKCksXHJcbiAgICAgICk7XHJcbiAgICB9XHJcbiAgICBpZiAoXHJcbiAgICAgIHR5cGVvZiBpbnZpdGF0aW9uLnRva2VuICE9PSBcInN0cmluZ1wiIHx8XHJcbiAgICAgICFpbnZpdGF0aW9uVG9rZW5QYXR0ZXJuLnRlc3QoaW52aXRhdGlvbi50b2tlbikgfHxcclxuICAgICAgdHlwZW9mIGludml0YXRpb24uZW1haWwgIT09IFwic3RyaW5nXCIgfHxcclxuICAgICAgdHlwZW9mIGludml0YXRpb24uZnVsbF9uYW1lICE9PSBcInN0cmluZ1wiXHJcbiAgICApIHtcclxuICAgICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcImZhaWxlZFwiKTtcclxuICAgIH1cclxuXHJcbiAgICBjb25zdCBsaW5rID0gaW52aXRhdGlvbkxpbmsoYXBwVXJsLCBpbnZpdGF0aW9uLnRva2VuKTtcclxuICAgIGNvbnN0IGRlc2lnbiA9IGF3YWl0IHJlYWRFbWFpbERlc2lnbihlbnYsIGZldGNoZXIpO1xyXG4gICAgY29uc3QgbmFtZSA9IGVzY2FwZUF1dGhIdG1sKGludml0YXRpb24uZnVsbF9uYW1lKTtcclxuICAgIGNvbnN0IHNhZmVMaW5rID0gZXNjYXBlQXV0aEh0bWwobGluayk7XHJcbiAgICBjb25zdCB0aXRsZSA9IFwi2K/YudmI2Kkg2YTZhNin2YbYttmF2KfZhSDYpdmE2Ykg2YHYsdmK2YIg2KfZhNi52YXZhCB8IFN0YWZmIGludml0YXRpb25cIjtcclxuICAgIGNvbnN0IHRleHQgPVxyXG4gICAgICBg2YXYsdit2KjZi9inICR7aW52aXRhdGlvbi5mdWxsX25hbWV92IxcXG7YqtmF2Kog2K/YudmI2KrZgyDZhNmE2KfZhti22YXYp9mFINil2YTZiSDZgdix2YrZgiDYp9mE2LnZhdmELiDYp9mB2KrYrSDYp9mE2LHYp9io2Lcg2KfZhNiq2KfZhNmKINmE2YTYqtit2YLZgiDZhdmGINin2YTYr9i52YjYqSDZiNil2YPZhdin2YQg2KXZhti02KfYoSDYrdiz2KfYqNmDOlxcbiR7bGlua31cXG5cXG5IZWxsbyAke2ludml0YXRpb24uZnVsbF9uYW1lfSxcXG5Zb3UgaGF2ZSBiZWVuIGludml0ZWQgdG8gam9pbiB0aGUgc3RhZmYgdGVhbS4gT3BlbiB0aGlzIGxpbmsgdG8gdmVyaWZ5IHRoZSBpbnZpdGF0aW9uIGFuZCBmaW5pc2ggc2V0dGluZyB1cCB5b3VyIGFjY291bnQ6XFxuJHtsaW5rfVxcblxcbtin2YTYsdin2KjYtyDYtdin2YTYrSDZhNmF2LHYqSDZiNin2K3Yr9ipINmI2YTZhdiv2Kkg2LPYqNi52Kkg2KPZitin2YUuIFRoaXMgbGluayBpcyBzaW5nbGUtdXNlIGFuZCBleHBpcmVzIGluIHNldmVuIGRheXMuYDtcclxuICAgIGxldCBlbWFpbFNlbnQgPSBmYWxzZTtcclxuICAgIHRyeSB7XHJcbiAgICAgIGNvbnN0IGVtYWlsOiBSZXNlbmRFbWFpbCA9IHtcclxuICAgICAgICAgIGZyb20sXHJcbiAgICAgICAgICB0bzogaW52aXRhdGlvbi5lbWFpbCxcclxuICAgICAgICAgIHN1YmplY3Q6IHRpdGxlLFxyXG4gICAgICAgICAgdGV4dCxcclxuICAgICAgICAgIGh0bWw6IGVtYWlsU2hlbGxIdG1sKFxyXG4gICAgICAgICAgICBgPGgxPiR7dGl0bGV9PC9oMT48cD7Zhdix2K3YqNmL2KcgJHtuYW1lfdiMINiq2YXYqiDYr9i52YjYqtmDINmE2YTYp9mG2LbZhdin2YUg2KXZhNmJINmB2LHZitmCINin2YTYudmF2YQuPC9wPjxwPkhlbGxvICR7bmFtZX0sIHlvdSBoYXZlIGJlZW4gaW52aXRlZCB0byBqb2luIHRoZSBzdGFmZiB0ZWFtLjwvcD48cD48YSBocmVmPVwiJHtzYWZlTGlua31cIiBzdHlsZT1cImRpc3BsYXk6aW5saW5lLWJsb2NrO3BhZGRpbmc6MTJweCAyMHB4O2JhY2tncm91bmQ6IzA3OEE3NTtjb2xvcjojZmZmO3RleHQtZGVjb3JhdGlvbjpub25lO2JvcmRlci1yYWRpdXM6OHB4XCI+2YHYqtitINin2YTYr9i52YjYqSAvIE9wZW4gaW52aXRhdGlvbjwvYT48L3A+PHA+2KfZhNix2KfYqNi3INi12KfZhNitINmE2YXYsdipINmI2KfYrdiv2Kkg2YjZhNmF2K/YqSDYs9io2LnYqSDYo9mK2KfZhS48YnI+VGhpcyBsaW5rIGlzIHNpbmdsZS11c2UgYW5kIGV4cGlyZXMgaW4gc2V2ZW4gZGF5cy48L3A+YCxcclxuICAgICAgICAgICAgZGVzaWduLFxyXG4gICAgICAgICAgICBcInJ0bFwiLFxyXG4gICAgICAgICAgKSxcclxuICAgICAgICAgIHJlcGx5VG86IGVudihcIkVNQUlMX1JFUExZX1RPXCIpID8/IG51bGwsXHJcbiAgICAgICAgfTtcclxuICAgICAgLy8gU3RhZmYgaW52aXRhdGlvbnMgdXNlIEJyZXZvIHdoZW5ldmVyIGl0cyBrZXkgaXMgY29uZmlndXJlZCwgbWF0Y2hpbmdcclxuICAgICAgLy8gdGhlIHByb3ZpZGVyIHVzZWQgYnkgdGhlIGFwcCdzIGF1dGhlbnRpY2F0aW9uIE9UUCBtZXNzYWdlcy4gUmVzZW5kIGlzXHJcbiAgICAgIC8vIG9ubHkgYSBmYWxsYmFjayBmb3IgZGVwbG95bWVudHMgd2l0aG91dCBhIEJyZXZvIGtleS5cclxuICAgICAgbGV0IHByb3ZpZGVyID0gYnJldm9LZXkgPyBcImJyZXZvXCIgOiBcInJlc2VuZFwiO1xyXG4gICAgICBsZXQgcmVzdWx0ID0gZGVwcy5zZW5kXHJcbiAgICAgICAgPyBhd2FpdCBkZXBzLnNlbmQoYnJldm9LZXkgfHwgcmVzZW5kS2V5LCBlbWFpbClcclxuICAgICAgICA6IGJyZXZvS2V5XHJcbiAgICAgICAgPyBhd2FpdCBzZW5kRW1haWwoYnJldm9LZXksIGVtYWlsLCBmZXRjaGVyKVxyXG4gICAgICAgIDogYXdhaXQgc2VuZFdpdGhSZXNlbmQocmVzZW5kS2V5LCBlbWFpbCwgZmV0Y2hlcik7XHJcbiAgICAgIGlmICghcmVzdWx0Lm9rICYmICFkZXBzLnNlbmQgJiYgYnJldm9LZXkgJiYgcmVzZW5kS2V5KSB7XHJcbiAgICAgICAgcHJvdmlkZXIgPSBcInJlc2VuZFwiO1xyXG4gICAgICAgIHJlc3VsdCA9IGF3YWl0IHNlbmRXaXRoUmVzZW5kKHJlc2VuZEtleSwgZW1haWwsIGZldGNoZXIpO1xyXG4gICAgICB9XHJcbiAgICAgIGVtYWlsU2VudCA9IHJlc3VsdC5vaztcclxuICAgICAgaWYgKGVtYWlsU2VudCkge1xyXG4gICAgICAgIGNvbnNvbGUubG9nKFwic3RhZmYgaW52aXRhdGlvbiBlbWFpbCBhY2NlcHRlZCBieSBwcm92aWRlclwiLCB7XHJcbiAgICAgICAgICBwcm92aWRlcixcclxuICAgICAgICAgIG1lc3NhZ2VJZDogcmVzdWx0LmlkID8/IG51bGwsXHJcbiAgICAgICAgfSk7XHJcbiAgICAgICAgaWYgKHByb3ZpZGVyID09PSBcImJyZXZvXCIgJiYgcmVzdWx0LmlkKSB7XHJcbiAgICAgICAgICBjb25zdCBkZWxpdmVyeSA9IGF3YWl0IHdhaXRGb3JCcmV2b0RlbGl2ZXJ5RXZlbnQoXHJcbiAgICAgICAgICAgIGJyZXZvS2V5LFxyXG4gICAgICAgICAgICByZXN1bHQuaWQsXHJcbiAgICAgICAgICAgIGZldGNoZXIsXHJcbiAgICAgICAgICApO1xyXG4gICAgICAgICAgY29uc29sZS5sb2coXCJzdGFmZiBpbnZpdGF0aW9uIGRlbGl2ZXJ5IGV2ZW50XCIsIHtcclxuICAgICAgICAgICAgZXZlbnQ6IGRlbGl2ZXJ5Py5ldmVudCA/PyBcIm5vdF92aXNpYmxlX3lldFwiLFxyXG4gICAgICAgICAgICByZWFzb246IGRlbGl2ZXJ5Py5yZWFzb24gPz8gbnVsbCxcclxuICAgICAgICAgIH0pO1xyXG4gICAgICAgIH1cclxuICAgICAgfSBlbHNlIHtcclxuICAgICAgICBjb25zdCBlcnJvckNsYXNzID0gcmVzdWx0LmVycm9yPy5tYXRjaCgvXihyZXNlbmR8YnJldm8pXFxzKyhcXGR7M30pL2kpO1xyXG4gICAgICAgIGNvbnNvbGUuZXJyb3IoXCJzdGFmZiBpbnZpdGF0aW9uIGVtYWlsIGRlbGl2ZXJ5IGZhaWxlZFwiLCB7XHJcbiAgICAgICAgICBwcm92aWRlcjogZXJyb3JDbGFzcz8uWzFdPy50b0xvd2VyQ2FzZSgpID8/IChyZXNlbmRLZXkgPyBcInJlc2VuZFwiIDogXCJicmV2b1wiKSxcclxuICAgICAgICAgIHN0YXR1czogZXJyb3JDbGFzcz8uWzJdID8/IFwibmV0d29ya19vcl9wcm92aWRlcl9lcnJvclwiLFxyXG4gICAgICAgIH0pO1xyXG4gICAgICB9XHJcbiAgICB9IGNhdGNoIHtcclxuICAgICAgZW1haWxTZW50ID0gZmFsc2U7XHJcbiAgICB9XHJcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKFxyXG4gICAgICB7XHJcbiAgICAgICAgb2s6IHRydWUsXHJcbiAgICAgICAgZW1haWxfc2VudDogZW1haWxTZW50LFxyXG4gICAgICAgIGFjY2VwdGFuY2VfdXJsOiBsaW5rLFxyXG4gICAgICAgIGludml0YXRpb246IHtcclxuICAgICAgICAgIGludml0YXRpb25faWQ6IGludml0YXRpb24uaW52aXRhdGlvbl9pZCxcclxuICAgICAgICAgIHRva2VuOiBpbnZpdGF0aW9uLnRva2VuLFxyXG4gICAgICAgICAgZW1haWw6IGludml0YXRpb24uZW1haWwsXHJcbiAgICAgICAgICBleHBpcmVzX2F0OiBpbnZpdGF0aW9uLmV4cGlyZXNfYXQsXHJcbiAgICAgICAgfSxcclxuICAgICAgfSxcclxuICAgICAgMjAwLFxyXG4gICAgICBpbnZpdGF0aW9uQ29yc0hlYWRlcnMoKSxcclxuICAgICk7XHJcbiAgfSBjYXRjaCB7XHJcbiAgICByZXR1cm4gc2FmZUludml0YXRpb25GYWlsdXJlKFwiZmFpbGVkXCIpO1xyXG4gIH1cclxufVxyXG5cclxuZXhwb3J0IGZ1bmN0aW9uIGludml0YXRpb25Db3JzSGVhZGVycygpOiBIZWFkZXJzSW5pdCB7XHJcbiAgcmV0dXJuIHtcclxuICAgIFwiQWNjZXNzLUNvbnRyb2wtQWxsb3ctT3JpZ2luXCI6IFwiKlwiLFxyXG4gICAgXCJBY2Nlc3MtQ29udHJvbC1BbGxvdy1IZWFkZXJzXCI6XHJcbiAgICAgIFwiYXV0aG9yaXphdGlvbiwgYXBpa2V5LCBjb250ZW50LXR5cGUsIHgtY2xpZW50LWluZm8sIHgtc3VwYWJhc2UtYXBpLXZlcnNpb25cIixcclxuICAgIFwiQWNjZXNzLUNvbnRyb2wtQWxsb3ctTWV0aG9kc1wiOiBcIlBPU1QsIE9QVElPTlNcIixcclxuICAgIFwiQWNjZXNzLUNvbnRyb2wtTWF4LUFnZVwiOiBcIjg2NDAwXCIsXHJcbiAgfTtcclxufVxyXG5cclxuLy8vIFRoZSBub3RpZmljYXRpb24gYXMgdGhlIGRhdGFiYXNlIGhhbmRzIGl0IG92ZXIuXHJcbmV4cG9ydCB0eXBlIEVtYWlsTm90aWZpY2F0aW9uID0ge1xyXG4gIG5vdGlmaWNhdGlvbklkOiBzdHJpbmc7XHJcbiAgdXNlcklkOiBzdHJpbmc7XHJcbiAgdHlwZTogc3RyaW5nO1xyXG4gIHRpdGxlQXI6IHN0cmluZztcclxuICB0aXRsZUVuOiBzdHJpbmc7XHJcbiAgYm9keUFyOiBzdHJpbmc7XHJcbiAgYm9keUVuOiBzdHJpbmc7XHJcbiAgLy8vIFRoZSBwdWJsaWMgcGljdHVyZSBvZiB0aGUgY2FtcGFpZ24sIGNoZWNrZWQgYnkgW3B1YmxpY0ltYWdlVXJsT2ZdLlxyXG4gIGltYWdlVXJsOiBzdHJpbmcgfCBudWxsO1xyXG59O1xyXG5cclxuLy8vIFRoZSBtYWlsIHN3aXRjaGVzIG9mIG9uZSBjdXN0b21lci5cclxuLy8vXHJcbi8vLyBbZW1haWxFbmFibGVkXSBpcyB0aGUgbWFzdGVyIGdhdGUgb2YgdGhpcyBjaGFubmVsIGFuZCBpdCBpcyBzZXBhcmF0ZSBmcm9tXHJcbi8vLyB0aGUgcHVzaCBnYXRlIG9uIHB1cnBvc2U6IGEgY3VzdG9tZXIgY2FuIHdhbnQgdGhlIG9yZGVyIHJlY2VpcHRzIGluIHRoZVxyXG4vLy8gbWFpbGJveCBhbmQgdGhlIHByb21vcyBub3doZXJlLlxyXG5leHBvcnQgdHlwZSBFbWFpbFByZWZlcmVuY2VzID0ge1xyXG4gIGVtYWlsRW5hYmxlZDogYm9vbGVhbjtcclxuICBvcmRlclN0YXR1czogYm9vbGVhbjtcclxuICBwcm9tbzogYm9vbGVhbjtcclxuICBsb3lhbHR5OiBib29sZWFuO1xyXG4gIHN5c3RlbTogYm9vbGVhbjtcclxufTtcclxuXHJcbi8vLyBXaGVyZSBvbmUgY3VzdG9tZXIgaXMgcmVhY2hhYmxlIGJ5IG1haWwuXHJcbmV4cG9ydCB0eXBlIEVtYWlsQ3VzdG9tZXIgPSB7XHJcbiAgYWRkcmVzczogc3RyaW5nO1xyXG4gIGxhbmd1YWdlOiBzdHJpbmcgfCBudWxsO1xyXG4gIGZ1bGxOYW1lPzogc3RyaW5nIHwgbnVsbDtcclxufTtcclxuXHJcbi8vLyBPbmUgZGVsaXZlcnkgYXR0ZW1wdCwgd3JpdHRlbiB0byBlbmdhZ2VtZW50LmVtYWlsX2RlbGl2ZXJpZXMuXHJcbmV4cG9ydCB0eXBlIEVtYWlsRGVsaXZlcnlSZWNvcmQgPSB7XHJcbiAgbm90aWZpY2F0aW9uSWQ6IHN0cmluZyB8IG51bGw7XHJcbiAgdXNlcklkOiBzdHJpbmc7XHJcbiAgc3RhdHVzOiBcInNlbnRcIiB8IFwiZmFpbGVkXCIgfCBcInNraXBwZWRcIjtcclxuICBlcnJvcjogc3RyaW5nIHwgbnVsbDtcclxufTtcclxuXHJcbi8vLyBFdmVyeXRoaW5nIHRoZSBoYW5kbGVyIG5lZWRzIGZyb20gdGhlIG91dHNpZGUgd29ybGQuXHJcbmV4cG9ydCB0eXBlIEVtYWlsRGVwcyA9IHtcclxuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZDtcclxuICBmZXRjaDogdHlwZW9mIGZldGNoO1xyXG4gIHN0b3JlOiBFbWFpbFN0b3JlO1xyXG4gIC8vLyBIYW5kcyBvbmUgbWVzc2FnZSB0byB0aGUgcHJvdmlkZXIuXHJcbiAgc2VuZDogKGFwaUtleTogc3RyaW5nLCBlbWFpbDogQnJldm9FbWFpbCkgPT4gUHJvbWlzZTxCcmV2b1Jlc3VsdD47XHJcbiAgLy8vIFRoZSBITUFDIG9mIGFuIHVuc3Vic2NyaWJlIGxpbmsuXHJcbiAgdW5zdWJzY3JpYmVUb2tlbjogKHVzZXJJZDogc3RyaW5nLCBzZWNyZXQ6IHN0cmluZykgPT4gUHJvbWlzZTxzdHJpbmc+O1xyXG59O1xyXG5cclxuZXhwb3J0IHR5cGUgTWFya2V0aW5nQ29uc2VudFN0YXR1cyA9IFwiZ3JhbnRlZFwiIHwgXCJyZXZva2VkXCIgfCBcIm1pc3NpbmdcIjtcclxuXHJcbmV4cG9ydCB0eXBlIE1hcmtldGluZ0NvbnNlbnRDaGVjayA9IHtcclxuICBzdGF0dXM6IE1hcmtldGluZ0NvbnNlbnRTdGF0dXM7XHJcbn07XHJcblxyXG5leHBvcnQgdHlwZSBWZXJpZmllZEVtYWlsQ2hlY2sgPSB7XHJcbiAgYWRkcmVzczogc3RyaW5nO1xyXG4gIGF1dGhFbWFpbDogc3RyaW5nIHwgbnVsbDtcclxuICB2ZXJpZmllZDogYm9vbGVhbjtcclxuICBtYXRjaGVzUHJvZmlsZTogYm9vbGVhbjtcclxufSB8IG51bGw7XHJcblxyXG4vLy8gVGhlIGRhdGFiYXNlIHNpZGUgb2YgdGhlIGhhbmRsZXIuXHJcbmV4cG9ydCB0eXBlIEVtYWlsU3RvcmUgPSB7XHJcbiAgcmVhZEN1c3RvbWVyOiAodXNlcklkOiBzdHJpbmcpID0+IFByb21pc2U8RW1haWxDdXN0b21lciB8IG51bGw+O1xyXG4gIHJlYWRQcmVmZXJlbmNlczogKHVzZXJJZDogc3RyaW5nKSA9PiBQcm9taXNlPEVtYWlsUHJlZmVyZW5jZXMgfCBudWxsPjtcclxuICByZWNvcmREZWxpdmVyeTogKGRlbGl2ZXJ5OiBFbWFpbERlbGl2ZXJ5UmVjb3JkKSA9PiBQcm9taXNlPHZvaWQ+O1xyXG4gIC8vLyBUdXJucyB0aGUgbWFpbCBnYXRlIG9mZiwgdGhlIG9uZSB0aGluZyBhbiB1bnN1YnNjcmliZSBsaW5rIGlzIGFsbG93ZWQgdG9cclxuICAvLy8gY2hhbmdlIHdpdGhvdXQgYSBzZXNzaW9uLlxyXG4gIHNldEVtYWlsRGlzYWJsZWQ6ICh1c2VySWQ6IHN0cmluZykgPT4gUHJvbWlzZTxib29sZWFuPjtcclxuICByZWFkTWFya2V0aW5nQ29uc2VudD86IChcclxuICAgIHVzZXJJZDogc3RyaW5nLFxyXG4gICAgY2hhbm5lbDogXCJlbWFpbFwiLFxyXG4gICAgcHVycG9zZTogXCJwcm9tb3Rpb25zXCIgfCBcImxveWFsdHlfbWFya2V0aW5nXCIsXHJcbiAgKSA9PiBQcm9taXNlPE1hcmtldGluZ0NvbnNlbnRDaGVjaz47XHJcbiAgcmVhZFZlcmlmaWVkRW1haWw/OiAodXNlcklkOiBzdHJpbmcpID0+IFByb21pc2U8VmVyaWZpZWRFbWFpbENoZWNrPjtcclxuICByZWFkTWFya2V0aW5nUmVjaXBpZW50PzogKFxyXG4gICAgbm90aWZpY2F0aW9uSWQ6IHN0cmluZyxcclxuICApID0+IFByb21pc2U8eyBjaGFubmVsOiBzdHJpbmc7IHB1cnBvc2U6IHN0cmluZyB9IHwgbnVsbD47XHJcbn07XHJcblxyXG5hc3luYyBmdW5jdGlvbiBtYXJrZXRpbmdDaGFubmVsU2tpcChcclxuICBzdG9yZTogRW1haWxTdG9yZSxcclxuICBub3RpZmljYXRpb25JZDogc3RyaW5nLFxyXG4pOiBQcm9taXNlPHN0cmluZyB8IG51bGw+IHtcclxuICBpZiAoIXN0b3JlLnJlYWRNYXJrZXRpbmdSZWNpcGllbnQpIHJldHVybiBudWxsO1xyXG4gIGNvbnN0IHJlY2lwaWVudCA9IGF3YWl0IHN0b3JlLnJlYWRNYXJrZXRpbmdSZWNpcGllbnQobm90aWZpY2F0aW9uSWQpO1xyXG4gIGlmICghcmVjaXBpZW50KSByZXR1cm4gbnVsbDtcclxuICByZXR1cm4gcmVjaXBpZW50LmNoYW5uZWwgPT09IFwiZW1haWxcIiA/IG51bGwgOiBcImNoYW5uZWxfbm90X3RhcmdldGVkXCI7XHJcbn1cclxuXHJcbmZ1bmN0aW9uIG1hcmtldGluZ1B1cnBvc2VGb3IoXHJcbiAgdHlwZTogc3RyaW5nLFxyXG4pOiBcInByb21vdGlvbnNcIiB8IFwibG95YWx0eV9tYXJrZXRpbmdcIiB8IG51bGwge1xyXG4gIGlmICh0eXBlID09PSBcInByb21vXCIpIHJldHVybiBcInByb21vdGlvbnNcIjtcclxuICBpZiAodHlwZSA9PT0gXCJsb3lhbHR5XCIpIHJldHVybiBcImxveWFsdHlfbWFya2V0aW5nXCI7XHJcbiAgcmV0dXJuIG51bGw7XHJcbn1cclxuXHJcbmFzeW5jIGZ1bmN0aW9uIG1hcmtldGluZ0VtYWlsU2tpcFJlYXNvbihcclxuICBzdG9yZTogRW1haWxTdG9yZSxcclxuICB1c2VySWQ6IHN0cmluZyxcclxuICB0eXBlOiBzdHJpbmcsXHJcbik6IFByb21pc2U8c3RyaW5nIHwgbnVsbD4ge1xyXG4gIGNvbnN0IHB1cnBvc2UgPSBtYXJrZXRpbmdQdXJwb3NlRm9yKHR5cGUpO1xyXG4gIGlmICghcHVycG9zZSkgcmV0dXJuIG51bGw7XHJcbiAgaWYgKCFzdG9yZS5yZWFkTWFya2V0aW5nQ29uc2VudCkgcmV0dXJuIFwibWFya2V0aW5nX2NvbnNlbnRfcmVxdWlyZWRcIjtcclxuICBjb25zdCBjaGVjayA9IGF3YWl0IHN0b3JlLnJlYWRNYXJrZXRpbmdDb25zZW50KHVzZXJJZCwgXCJlbWFpbFwiLCBwdXJwb3NlKTtcclxuICBpZiAoY2hlY2suc3RhdHVzICE9PSBcImdyYW50ZWRcIikge1xyXG4gICAgcmV0dXJuIGNoZWNrLnN0YXR1cyA9PT0gXCJyZXZva2VkXCJcclxuICAgICAgPyBcIm1hcmtldGluZ19jb25zZW50X3Jldm9rZWRcIlxyXG4gICAgICA6IFwibWFya2V0aW5nX2NvbnNlbnRfcmVxdWlyZWRcIjtcclxuICB9XHJcbiAgY29uc3QgdmVyaWZpZWQgPSBzdG9yZS5yZWFkVmVyaWZpZWRFbWFpbFxyXG4gICAgPyBhd2FpdCBzdG9yZS5yZWFkVmVyaWZpZWRFbWFpbCh1c2VySWQpXHJcbiAgICA6IG51bGw7XHJcbiAgY29uc3QgdmVyaWZpZWRPayA9IHZlcmlmaWVkICE9PSBudWxsICYmIHZlcmlmaWVkLnZlcmlmaWVkICYmXHJcbiAgICB2ZXJpZmllZC5tYXRjaGVzUHJvZmlsZTtcclxuICByZXR1cm4gdmVyaWZpZWRPayA/IG51bGwgOiBcImVtYWlsX25vdF92ZXJpZmllZFwiO1xyXG59XHJcblxyXG5leHBvcnQgdHlwZSBFbWFpbFJlc3VsdCA9IHtcclxuICBzZW50OiBudW1iZXI7XHJcbiAgZmFpbGVkOiBudW1iZXI7XHJcbiAgc2tpcHBlZDogYm9vbGVhbjtcclxuICByZWFzb24/OiBzdHJpbmc7XHJcbn07XHJcblxyXG4vLy8gUmVhZHMgdGhlIG5vdGlmaWNhdGlvbiBvdXQgb2YgdGhlIHJlcXVlc3QgYm9keS5cclxuZXhwb3J0IGZ1bmN0aW9uIHBhcnNlRW1haWxOb3RpZmljYXRpb24oXHJcbiAgYm9keTogYW55LFxyXG4gIGFsbG93ZWRJbWFnZUhvc3Q6IHN0cmluZyB8IG51bGwgPSBudWxsLFxyXG4pOiBFbWFpbE5vdGlmaWNhdGlvbiB8IG51bGwge1xyXG4gIGlmICghYm9keSB8fCB0eXBlb2YgYm9keSAhPT0gXCJvYmplY3RcIikgcmV0dXJuIG51bGw7XHJcbiAgY29uc3Qgbm90aWZpY2F0aW9uSWQgPSBib2R5Lm5vdGlmaWNhdGlvbl9pZCA/PyBib2R5Lm5vdGlmaWNhdGlvbklkO1xyXG4gIGNvbnN0IHVzZXJJZCA9IGJvZHkudXNlcl9pZCA/PyBib2R5LnVzZXJJZDtcclxuICBpZiAodHlwZW9mIG5vdGlmaWNhdGlvbklkICE9PSBcInN0cmluZ1wiIHx8IHR5cGVvZiB1c2VySWQgIT09IFwic3RyaW5nXCIpIHtcclxuICAgIHJldHVybiBudWxsO1xyXG4gIH1cclxuICBjb25zdCBwYXlsb2FkID0gYm9keS5wYXlsb2FkICYmIHR5cGVvZiBib2R5LnBheWxvYWQgPT09IFwib2JqZWN0XCJcclxuICAgID8gYm9keS5wYXlsb2FkXHJcbiAgICA6IHt9O1xyXG4gIHJldHVybiB7XHJcbiAgICBub3RpZmljYXRpb25JZCxcclxuICAgIHVzZXJJZCxcclxuICAgIHR5cGU6IHR5cGVvZiBib2R5LnR5cGUgPT09IFwic3RyaW5nXCIgPyBib2R5LnR5cGUgOiBcInN5c3RlbVwiLFxyXG4gICAgdGl0bGVBcjogdHlwZW9mIGJvZHkudGl0bGVfYXIgPT09IFwic3RyaW5nXCIgPyBib2R5LnRpdGxlX2FyIDogXCJcIixcclxuICAgIHRpdGxlRW46IHR5cGVvZiBib2R5LnRpdGxlX2VuID09PSBcInN0cmluZ1wiID8gYm9keS50aXRsZV9lbiA6IFwiXCIsXHJcbiAgICBib2R5QXI6IHR5cGVvZiBib2R5LmJvZHlfYXIgPT09IFwic3RyaW5nXCIgPyBib2R5LmJvZHlfYXIgOiBcIlwiLFxyXG4gICAgYm9keUVuOiB0eXBlb2YgYm9keS5ib2R5X2VuID09PSBcInN0cmluZ1wiID8gYm9keS5ib2R5X2VuIDogXCJcIixcclxuICAgIGltYWdlVXJsOiBwdWJsaWNJbWFnZVVybE9mKHBheWxvYWQuaW1hZ2VfdXJsLCBhbGxvd2VkSW1hZ2VIb3N0KSxcclxuICB9O1xyXG59XHJcblxyXG4vLy8gVGhlIHR5cGUgb2YgdGhlIG5vdGlmaWNhdGlvbiBkZWNpZGVzIHdoaWNoIHN3aXRjaCBhcHBsaWVzLlxyXG5mdW5jdGlvbiBwcmVmZXJlbmNlS2V5Rm9yKHR5cGU6IHN0cmluZyk6IGtleW9mIEVtYWlsUHJlZmVyZW5jZXMgfCBudWxsIHtcclxuICBzd2l0Y2ggKHR5cGUpIHtcclxuICAgIGNhc2UgXCJvcmRlcl9zdGF0dXNcIjpcclxuICAgICAgcmV0dXJuIFwib3JkZXJTdGF0dXNcIjtcclxuICAgIGNhc2UgXCJwcm9tb1wiOlxyXG4gICAgICByZXR1cm4gXCJwcm9tb1wiO1xyXG4gICAgY2FzZSBcImxveWFsdHlcIjpcclxuICAgICAgcmV0dXJuIFwibG95YWx0eVwiO1xyXG4gICAgY2FzZSBcInN5c3RlbVwiOlxyXG4gICAgICByZXR1cm4gXCJzeXN0ZW1cIjtcclxuICAgIGRlZmF1bHQ6XHJcbiAgICAgIHJldHVybiBudWxsO1xyXG4gIH1cclxufVxyXG5cclxuLy8vIFRydWUgd2hlbiB0aGUgY3VzdG9tZXIgcmVhZHMgQXJhYmljLlxyXG5mdW5jdGlvbiB3YW50c0FyYWJpYyhsYW5ndWFnZTogc3RyaW5nIHwgbnVsbCk6IGJvb2xlYW4ge1xyXG4gIHJldHVybiAobGFuZ3VhZ2UgPz8gXCJcIikudG9Mb3dlckNhc2UoKS5zdGFydHNXaXRoKFwiYXJcIik7XHJcbn1cclxuXHJcbi8vLyBUaGUgdGV4dCBvZiB0aGUgbGFuZ3VhZ2UgdGhlIGN1c3RvbWVyIHJlYWRzLCB3aXRoIHRoZSBvdGhlciBvbmUgYXMgdGhlXHJcbi8vLyBmYWxsYmFjayBzbyBhIGhhbGYtZmlsbGVkIGNhbXBhaWduIHN0aWxsIHNlbmRzIHNvbWV0aGluZyByZWFkYWJsZS5cclxuZnVuY3Rpb24gdGV4dE9mKFxyXG4gIGxhbmd1YWdlOiBzdHJpbmcgfCBudWxsLFxyXG4gIGFyYWJpYzogc3RyaW5nLFxyXG4gIGVuZ2xpc2g6IHN0cmluZyxcclxuKTogc3RyaW5nIHtcclxuICBjb25zdCBbcHJpbWFyeSwgc2Vjb25kYXJ5XSA9IHdhbnRzQXJhYmljKGxhbmd1YWdlKVxyXG4gICAgPyBbYXJhYmljLCBlbmdsaXNoXVxyXG4gICAgOiBbZW5nbGlzaCwgYXJhYmljXTtcclxuICByZXR1cm4gcHJpbWFyeS50cmltKCkgfHwgc2Vjb25kYXJ5LnRyaW0oKTtcclxufVxyXG5cclxuLy8vIFRoZSBvbmx5IGNvcHkgb2YgYSBub3RpZmljYXRpb24gYW4gYWRkcmVzcyBnZXRzOiB0aGUgY3VzdG9tZXIncyBsYW5ndWFnZS5cclxuLy8vIFRoZSBvdGhlciBsYW5ndWFnZSBpcyBub3QgYXBwZW5kZWQsIGJlY2F1c2UgYSByZWFkZXIgdGhhdCBkaWQgbm90IGFzayBmb3JcclxuLy8vIGl0IGlzIG5vaXNlIGluIGEgbWFpbGJveC5cclxuZXhwb3J0IGZ1bmN0aW9uIGVtYWlsQ29udGVudE9mKFxyXG4gIG5vdGlmaWNhdGlvbjogRW1haWxOb3RpZmljYXRpb24sXHJcbiAgbGFuZ3VhZ2U6IHN0cmluZyB8IG51bGwsXHJcbiAgdmFyaWFibGVzOiBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+ID0ge30sXHJcbik6IHsgc3ViamVjdDogc3RyaW5nOyBib2R5OiBzdHJpbmcgfSB7XHJcbiAgcmV0dXJuIHtcclxuICAgIHN1YmplY3Q6IHJlcGxhY2VUZW1wbGF0ZShcclxuICAgICAgdGV4dE9mKGxhbmd1YWdlLCBub3RpZmljYXRpb24udGl0bGVBciwgbm90aWZpY2F0aW9uLnRpdGxlRW4pLFxyXG4gICAgICB2YXJpYWJsZXMsXHJcbiAgICApLFxyXG4gICAgYm9keTogcmVwbGFjZVRlbXBsYXRlKFxyXG4gICAgICB0ZXh0T2YobGFuZ3VhZ2UsIG5vdGlmaWNhdGlvbi5ib2R5QXIsIG5vdGlmaWNhdGlvbi5ib2R5RW4pLFxyXG4gICAgICB2YXJpYWJsZXMsXHJcbiAgICApLFxyXG4gIH07XHJcbn1cclxuXHJcbi8vLyBUaGUgSFRNTCB0ZXh0IG9mIGEgdmFsdWUsIHNvIGEgdGl0bGUgYW4gYWRtaW4gd3JvdGUgY2Fubm90IG9wZW4gYSB0YWcuXHJcbmZ1bmN0aW9uIGVzY2FwZUh0bWwodmFsdWU6IHN0cmluZyk6IHN0cmluZyB7XHJcbiAgcmV0dXJuIHZhbHVlXHJcbiAgICAucmVwbGFjZSgvJi9nLCBcIiZhbXA7XCIpXHJcbiAgICAucmVwbGFjZSgvPC9nLCBcIiZsdDtcIilcclxuICAgIC5yZXBsYWNlKC8+L2csIFwiJmd0O1wiKVxyXG4gICAgLnJlcGxhY2UoL1wiL2csIFwiJnF1b3Q7XCIpO1xyXG59XHJcblxyXG4vLy8gVGhlIGJvZHkgb2YgdGhlIG1lc3NhZ2UuXHJcbi8vL1xyXG4vLy8gVGhlIHBpY3R1cmUgaXMgdGhlIHNhbWUgdmFsaWRhdGVkIHB1YmxpYyBVUkwgdGhlIHB1c2ggc2hvd3MsIGFuZCBpdCBpcyBsZWZ0XHJcbi8vLyBvdXQgZW50aXJlbHkgd2hlbiB0aGUgY2FtcGFpZ24gaGFzIG5vbmUuIEEgbWFpbCBjbGllbnQgY2Fubm90IHJ1biBzY3JpcHRzXHJcbi8vLyBmcm9tIGhlcmUsIGJ1dCBpdCBjYW4gc3RpbGwgYmUgZmVkIGEgVVJMIGJ5IGFuIGFkbWluLCBzbyBvbmx5IHRoZSBzdG9yYWdlXHJcbi8vLyBvYmplY3RzIG9mIHRoaXMgcHJvamVjdCBwYXNzLlxyXG5leHBvcnQgZnVuY3Rpb24gZW1haWxIdG1sT2YoXHJcbiAgbm90aWZpY2F0aW9uOiBFbWFpbE5vdGlmaWNhdGlvbixcclxuICBsYW5ndWFnZTogc3RyaW5nIHwgbnVsbCxcclxuICB1bnN1YnNjcmliZVVybDogc3RyaW5nLFxyXG4gIGRlc2lnbjogRW1haWxEZXNpZ24gPSBkZWZhdWx0RW1haWxEZXNpZ24sXHJcbiAgY3VzdG9tZXJOYW1lID0gXCJcIixcclxuICBhZGRyZXNzID0gXCJcIixcclxuKTogc3RyaW5nIHtcclxuICBjb25zdCBhcHBOYW1lID0gd2FudHNBcmFiaWMobGFuZ3VhZ2UpID8gZGVzaWduLmFwcE5hbWVBciA6IGRlc2lnbi5hcHBOYW1lRW47XHJcbiAgY29uc3QgY29udGVudCA9IGVtYWlsQ29udGVudE9mKG5vdGlmaWNhdGlvbiwgbGFuZ3VhZ2UsIHtcclxuICAgIGN1c3RvbWVyX25hbWU6IGN1c3RvbWVyTmFtZSxcclxuICAgIGFwcF9uYW1lOiBhcHBOYW1lLFxyXG4gICAgZW1haWw6IGFkZHJlc3MsXHJcbiAgfSk7XHJcbiAgY29uc3QgcnRsID0gd2FudHNBcmFiaWMobGFuZ3VhZ2UpO1xyXG4gIGNvbnN0IGltYWdlID0gbm90aWZpY2F0aW9uLmltYWdlVXJsXHJcbiAgICA/IGA8cCBzdHlsZT1cIm1hcmdpbjoxNnB4IDBcIj48aW1nIHNyYz1cIiR7XHJcbiAgICAgIGVzY2FwZUh0bWwobm90aWZpY2F0aW9uLmltYWdlVXJsKVxyXG4gICAgfVwiIGFsdD1cIlwiIHdpZHRoPVwiNTYwXCIgc3R5bGU9XCJtYXgtd2lkdGg6MTAwJTtib3JkZXItcmFkaXVzOjEycHg7ZGlzcGxheTpibG9ja1wiPjwvcD5gXHJcbiAgICA6IFwiXCI7XHJcbiAgY29uc3QgaGVhZGluZyA9XHJcbiAgICBgPGgxIHN0eWxlPVwiZm9udC1mYW1pbHk6c3lzdGVtLXVpLHNhbnMtc2VyaWY7Zm9udC1zaXplOjE4cHg7bWFyZ2luOjAgMCA4cHhcIj4ke1xyXG4gICAgICBlc2NhcGVIdG1sKGNvbnRlbnQuc3ViamVjdClcclxuICAgIH08L2gxPmA7XHJcbiAgY29uc3QgcGFyYWdyYXBoID1cclxuICAgIGA8cCBzdHlsZT1cImZvbnQtZmFtaWx5OnN5c3RlbS11aSxzYW5zLXNlcmlmO2ZvbnQtc2l6ZToxNXB4O2xpbmUtaGVpZ2h0OjEuNjttYXJnaW46MDt3aGl0ZS1zcGFjZTpwcmUtd3JhcFwiPiR7XHJcbiAgICAgIGVzY2FwZUh0bWwoY29udGVudC5ib2R5KVxyXG4gICAgfTwvcD5gO1xyXG4gIGNvbnN0IGZvb3RlciA9XHJcbiAgICBgPHAgc3R5bGU9XCJmb250LWZhbWlseTpzeXN0ZW0tdWksc2Fucy1zZXJpZjtmb250LXNpemU6MTJweDtjb2xvcjojNmI3MjgwO21hcmdpbjoyNHB4IDAgMFwiPmAgK1xyXG4gICAgKHJ0bFxyXG4gICAgICA/IGA8YSBocmVmPVwiJHtlc2NhcGVIdG1sKHVuc3Vic2NyaWJlVXJsKX1cIj7YpdmK2YLYp9mBINix2LPYp9im2YQg2KfZhNio2LHZitivPC9hPmBcclxuICAgICAgOiBgPGEgaHJlZj1cIiR7ZXNjYXBlSHRtbCh1bnN1YnNjcmliZVVybCl9XCI+U3RvcCB0aGVzZSBlLW1haWxzPC9hPmApICtcclxuICAgIGA8L3A+YDtcclxuICByZXR1cm4gZW1haWxTaGVsbEh0bWwoXHJcbiAgICBoZWFkaW5nICsgaW1hZ2UgKyBwYXJhZ3JhcGggKyBmb290ZXIsXHJcbiAgICBkZXNpZ24sXHJcbiAgICBydGwgPyBcInJ0bFwiIDogXCJsdHJcIixcclxuICApO1xyXG59XHJcblxyXG4vLy8gVGhlIGhleCBITUFDLVNIQTI1NiBvZiBhIHVzZXIgaWQuXHJcbi8vL1xyXG4vLy8gVGhlIHVuc3Vic2NyaWJlIGxpbmsgaXMgY2xpY2tlZCB3aXRob3V0IGEgc2Vzc2lvbiwgc28gaXQgaGFzIHRvIGNhcnJ5IGl0c1xyXG4vLy8gb3duIHByb29mIHRoYXQgaXQgd2FzIG1hZGUgYnkgdGhpcyBzZXJ2ZXIgZm9yIHRoYXQgY3VzdG9tZXIuIFRoZSBzZWNyZXRcclxuLy8vIG5ldmVyIGFwcGVhcnMgaW4gdGhlIGxpbms7IG9ubHkgaXRzIGRpZ2VzdCBvdmVyIHRoZSB1c2VyIGlkIGRvZXMsIHdoaWNoIGlzXHJcbi8vLyB1c2VsZXNzIGZvciBhbnkgb3RoZXIgY3VzdG9tZXIuXHJcbmV4cG9ydCBhc3luYyBmdW5jdGlvbiB1bnN1YnNjcmliZVRva2VuRm9yKFxyXG4gIHVzZXJJZDogc3RyaW5nLFxyXG4gIHNlY3JldDogc3RyaW5nLFxyXG4pOiBQcm9taXNlPHN0cmluZz4ge1xyXG4gIGNvbnN0IGtleSA9IGF3YWl0IGNyeXB0by5zdWJ0bGUuaW1wb3J0S2V5KFxyXG4gICAgXCJyYXdcIixcclxuICAgIG5ldyBUZXh0RW5jb2RlcigpLmVuY29kZShzZWNyZXQpLFxyXG4gICAgeyBuYW1lOiBcIkhNQUNcIiwgaGFzaDogXCJTSEEtMjU2XCIgfSxcclxuICAgIGZhbHNlLFxyXG4gICAgW1wic2lnblwiXSxcclxuICApO1xyXG4gIGNvbnN0IHNpZ25hdHVyZSA9IGF3YWl0IGNyeXB0by5zdWJ0bGUuc2lnbihcclxuICAgIFwiSE1BQ1wiLFxyXG4gICAga2V5LFxyXG4gICAgbmV3IFRleHRFbmNvZGVyKCkuZW5jb2RlKHVzZXJJZCksXHJcbiAgKTtcclxuICByZXR1cm4gQXJyYXkuZnJvbShuZXcgVWludDhBcnJheShzaWduYXR1cmUpKVxyXG4gICAgLm1hcCgoYnl0ZSkgPT4gYnl0ZS50b1N0cmluZygxNikucGFkU3RhcnQoMiwgXCIwXCIpKVxyXG4gICAgLmpvaW4oXCJcIik7XHJcbn1cclxuXHJcbi8vLyBUaGUgbGluayBhIHJlYWRlciBpcyBzZW50LiBJdCBpcyB0aGUgYWRkcmVzcyBvZiB0aGlzIGZ1bmN0aW9uLCBzbyBvbmVcclxuLy8vIGRlcGxveW1lbnQgc2VydmVzIGJvdGggdGhlIGRlbGl2ZXJ5IGFuZCB0aGUgdW5zdWJzY3JpYmUuXHJcbmV4cG9ydCBmdW5jdGlvbiB1bnN1YnNjcmliZVVybE9mKFxyXG4gIHJlcXVlc3RVcmw6IHN0cmluZyxcclxuICB1c2VySWQ6IHN0cmluZyxcclxuICB0b2tlbjogc3RyaW5nLFxyXG4pOiBzdHJpbmcge1xyXG4gIGNvbnN0IHVybCA9IG5ldyBVUkwocmVxdWVzdFVybCk7XHJcbiAgdXJsLnBhdGhuYW1lID0gXCIvZnVuY3Rpb25zL3YxL3NlbmQtZW1haWwvdW5zdWJzY3JpYmVcIjtcclxuICB1cmwuc2VhcmNoID0gbmV3IFVSTFNlYXJjaFBhcmFtcyh7IHVzZXJfaWQ6IHVzZXJJZCwgdG9rZW4gfSkudG9TdHJpbmcoKTtcclxuICByZXR1cm4gdXJsLnRvU3RyaW5nKCk7XHJcbn1cclxuXHJcbi8vLyBUcnVlIHdoZW4gdHdvIGRpZ2VzdHMgYXJlIGVxdWFsLCB3aXRob3V0IGxlYWtpbmcgd2hpY2ggYnl0ZSBkaWZmZXJzLlxyXG5mdW5jdGlvbiB0b2tlbnNFcXVhbChhOiBzdHJpbmcsIGI6IHN0cmluZyk6IGJvb2xlYW4ge1xyXG4gIGlmIChhLmxlbmd0aCAhPT0gYi5sZW5ndGggfHwgYS5sZW5ndGggPT09IDApIHJldHVybiBmYWxzZTtcclxuICBsZXQgZGlmZiA9IDA7XHJcbiAgZm9yIChsZXQgaSA9IDA7IGkgPCBhLmxlbmd0aDsgaSsrKSBkaWZmIHw9IGEuY2hhckNvZGVBdChpKSBeIGIuY2hhckNvZGVBdChpKTtcclxuICByZXR1cm4gZGlmZiA9PT0gMDtcclxufVxyXG5cclxuLy8vIFRoZSB3aG9sZSBkZWxpdmVyeSBvZiBvbmUgbm90aWZpY2F0aW9uLlxyXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gZGVsaXZlckVtYWlsKFxyXG4gIG5vdGlmaWNhdGlvbjogRW1haWxOb3RpZmljYXRpb24sXHJcbiAgZGVwczogRW1haWxEZXBzLFxyXG4gIHJlcXVlc3RVcmw6IHN0cmluZyxcclxuKTogUHJvbWlzZTxFbWFpbFJlc3VsdD4ge1xyXG4gIGNvbnN0IHN0b3JlID0gZGVwcy5zdG9yZTtcclxuICBjb25zdCBjdXN0b21lciA9IGF3YWl0IHN0b3JlLnJlYWRDdXN0b21lcihub3RpZmljYXRpb24udXNlcklkKTtcclxuICBjb25zdCBhZGRyZXNzID0gY3VzdG9tZXI/LmFkZHJlc3MudHJpbSgpID8/IFwiXCI7XHJcbiAgY29uc3QgcHJlZmVyZW5jZXM6IEVtYWlsUHJlZmVyZW5jZXMgPVxyXG4gICAgKGF3YWl0IHN0b3JlLnJlYWRQcmVmZXJlbmNlcyhub3RpZmljYXRpb24udXNlcklkKSkgPz8ge1xyXG4gICAgICBlbWFpbEVuYWJsZWQ6IGZhbHNlLFxyXG4gICAgICBvcmRlclN0YXR1czogdHJ1ZSxcclxuICAgICAgcHJvbW86IHRydWUsXHJcbiAgICAgIGxveWFsdHk6IHRydWUsXHJcbiAgICAgIHN5c3RlbTogdHJ1ZSxcclxuICAgIH07XHJcblxyXG4gIGNvbnN0IG1hcmtldGluZ1NraXAgPVxyXG4gICAgKGF3YWl0IG1hcmtldGluZ0NoYW5uZWxTa2lwKHN0b3JlLCBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQpKSA/P1xyXG4gICAgICBhd2FpdCBtYXJrZXRpbmdFbWFpbFNraXBSZWFzb24oXHJcbiAgICAgICAgc3RvcmUsXHJcbiAgICAgICAgbm90aWZpY2F0aW9uLnVzZXJJZCxcclxuICAgICAgICBub3RpZmljYXRpb24udHlwZSxcclxuICAgICAgKTtcclxuICBpZiAobWFya2V0aW5nU2tpcCkge1xyXG4gICAgYXdhaXQgc3RvcmUucmVjb3JkRGVsaXZlcnkoe1xyXG4gICAgICBub3RpZmljYXRpb25JZDogbm90aWZpY2F0aW9uLm5vdGlmaWNhdGlvbklkLFxyXG4gICAgICB1c2VySWQ6IG5vdGlmaWNhdGlvbi51c2VySWQsXHJcbiAgICAgIHN0YXR1czogXCJza2lwcGVkXCIsXHJcbiAgICAgIGVycm9yOiBtYXJrZXRpbmdTa2lwLFxyXG4gICAgfSk7XHJcbiAgICByZXR1cm4geyBzZW50OiAwLCBmYWlsZWQ6IDAsIHNraXBwZWQ6IHRydWUsIHJlYXNvbjogbWFya2V0aW5nU2tpcCB9O1xyXG4gIH1cclxuXHJcbiAgY29uc3QgcHJlZmVyZW5jZUtleSA9IHByZWZlcmVuY2VLZXlGb3Iobm90aWZpY2F0aW9uLnR5cGUpO1xyXG4gIGNvbnN0IHNraXBSZWFzb24gPSAhYWRkcmVzc1xyXG4gICAgPyBcIm5vX2FkZHJlc3NcIlxyXG4gICAgOiBwcmVmZXJlbmNlcy5lbWFpbEVuYWJsZWQgIT09IHRydWVcclxuICAgID8gXCJlbWFpbF9kaXNhYmxlZFwiXHJcbiAgICA6IHByZWZlcmVuY2VLZXkgIT09IG51bGwgJiYgcHJlZmVyZW5jZXNbcHJlZmVyZW5jZUtleV0gPT09IGZhbHNlXHJcbiAgICA/IFwidHlwZV9kaXNhYmxlZFwiXHJcbiAgICA6IG51bGw7XHJcblxyXG4gIGlmIChza2lwUmVhc29uKSB7XHJcbiAgICAvLyBBIHNraXAgaXMgYSBkZWxpdmVyeSBzdGF0ZSBvZiBpdHMgb3duLCBzbyB0aGUgYWRtaW4gY2FuIHRlbGwgYSBjdXN0b21lclxyXG4gICAgLy8gd2hvIHN3aXRjaGVkIHRoZSBtYWlsIG9mZiBmcm9tIGEgc2VuZCB0aGF0IGJyb2tlLlxyXG4gICAgYXdhaXQgc3RvcmUucmVjb3JkRGVsaXZlcnkoe1xyXG4gICAgICBub3RpZmljYXRpb25JZDogbm90aWZpY2F0aW9uLm5vdGlmaWNhdGlvbklkLFxyXG4gICAgICB1c2VySWQ6IG5vdGlmaWNhdGlvbi51c2VySWQsXHJcbiAgICAgIHN0YXR1czogXCJza2lwcGVkXCIsXHJcbiAgICAgIGVycm9yOiBza2lwUmVhc29uLFxyXG4gICAgfSk7XHJcbiAgICByZXR1cm4geyBzZW50OiAwLCBmYWlsZWQ6IDAsIHNraXBwZWQ6IHRydWUsIHJlYXNvbjogc2tpcFJlYXNvbiB9O1xyXG4gIH1cclxuXHJcbiAgY29uc3QgYXBpS2V5ID0gZGVwcy5lbnYoXCJCUkVWT19BUElfS0VZXCIpID8/IFwiXCI7XHJcbiAgY29uc3QgZnJvbSA9IGRlcHMuZW52KFwiRU1BSUxfRlJPTVwiKSA/PyBcIlwiO1xyXG4gIGlmICghYXBpS2V5IHx8ICFmcm9tKSB7XHJcbiAgICBhd2FpdCBzdG9yZS5yZWNvcmREZWxpdmVyeSh7XHJcbiAgICAgIG5vdGlmaWNhdGlvbklkOiBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQsXHJcbiAgICAgIHVzZXJJZDogbm90aWZpY2F0aW9uLnVzZXJJZCxcclxuICAgICAgc3RhdHVzOiBcImZhaWxlZFwiLFxyXG4gICAgICBlcnJvcjogXCJlbWFpbF9ub3RfY29uZmlndXJlZFwiLFxyXG4gICAgfSk7XHJcbiAgICByZXR1cm4ge1xyXG4gICAgICBzZW50OiAwLFxyXG4gICAgICBmYWlsZWQ6IDEsXHJcbiAgICAgIHNraXBwZWQ6IGZhbHNlLFxyXG4gICAgICByZWFzb246IFwiZW1haWxfbm90X2NvbmZpZ3VyZWRcIixcclxuICAgIH07XHJcbiAgfVxyXG5cclxuICBjb25zdCBzZWNyZXQgPSBkZXBzLmVudihcIkVNQUlMX1dFQkhPT0tfU0VDUkVUXCIpID8/IFwiXCI7XHJcbiAgY29uc3QgZGVzaWduID0gYXdhaXQgcmVhZEVtYWlsRGVzaWduKGRlcHMuZW52LCBkZXBzLmZldGNoKTtcclxuICBjb25zdCB0b2tlbiA9IGF3YWl0IGRlcHMudW5zdWJzY3JpYmVUb2tlbihub3RpZmljYXRpb24udXNlcklkLCBzZWNyZXQpO1xyXG4gIGNvbnN0IGFwcE5hbWUgPSB3YW50c0FyYWJpYyhjdXN0b21lciEubGFuZ3VhZ2UpXHJcbiAgICA/IGRlc2lnbi5hcHBOYW1lQXJcclxuICAgIDogZGVzaWduLmFwcE5hbWVFbjtcclxuICBjb25zdCB2YXJzID0ge1xyXG4gICAgY3VzdG9tZXJfbmFtZTogY3VzdG9tZXIhLmZ1bGxOYW1lID8/IFwiXCIsXHJcbiAgICBhcHBfbmFtZTogYXBwTmFtZSxcclxuICAgIGVtYWlsOiBhZGRyZXNzLFxyXG4gIH07XHJcbiAgY29uc3QgY29udGVudCA9IGVtYWlsQ29udGVudE9mKG5vdGlmaWNhdGlvbiwgY3VzdG9tZXIhLmxhbmd1YWdlLCB2YXJzKTtcclxuICBjb25zdCB1bnN1YnNjcmliZSA9IHVuc3Vic2NyaWJlVXJsT2YoXHJcbiAgICByZXF1ZXN0VXJsLFxyXG4gICAgbm90aWZpY2F0aW9uLnVzZXJJZCxcclxuICAgIHRva2VuLFxyXG4gICk7XHJcblxyXG4gIGNvbnN0IGVtYWlsOiBCcmV2b0VtYWlsID0ge1xyXG4gICAgZnJvbSxcclxuICAgIHRvOiBhZGRyZXNzLFxyXG4gICAgc3ViamVjdDogY29udGVudC5zdWJqZWN0LFxyXG4gICAgdGV4dDogYCR7Y29udGVudC5zdWJqZWN0fVxcblxcbiR7Y29udGVudC5ib2R5fVxcblxcbiR7dW5zdWJzY3JpYmV9YCxcclxuICAgIGh0bWw6IGVtYWlsSHRtbE9mKFxyXG4gICAgICBub3RpZmljYXRpb24sXHJcbiAgICAgIGN1c3RvbWVyIS5sYW5ndWFnZSxcclxuICAgICAgdW5zdWJzY3JpYmUsXHJcbiAgICAgIGRlc2lnbixcclxuICAgICAgY3VzdG9tZXIhLmZ1bGxOYW1lID8/IFwiXCIsXHJcbiAgICAgIGFkZHJlc3MsXHJcbiAgICApLFxyXG4gICAgcmVwbHlUbzogZGVwcy5lbnYoXCJFTUFJTF9SRVBMWV9UT1wiKSA/PyBudWxsLFxyXG4gICAgLy8gUkZDIDgwNTg6IGEgcmVhZGVyIHRoYXQgcHJlc3NlcyBcInVuc3Vic2NyaWJlXCIgb25jZSBpcyBvZmYsIHdpdGhvdXRcclxuICAgIC8vIHZpc2l0aW5nIGEgcGFnZSBhbmQgd2l0aG91dCBhIHNlc3Npb24uIFRoZSBsaW5rIGlzIHRoZSBzYW1lIG9uZSB0aGVcclxuICAgIC8vIGJvZHkgc2hvd3MsIHNvIHRoZSB0d28gY2FuIG5ldmVyIGRpc2FncmVlLlxyXG4gICAgaGVhZGVyczoge1xyXG4gICAgICBcIkxpc3QtVW5zdWJzY3JpYmVcIjogYDwke3Vuc3Vic2NyaWJlfT5gLFxyXG4gICAgICBcIkxpc3QtVW5zdWJzY3JpYmUtUG9zdFwiOiBcIkxpc3QtVW5zdWJzY3JpYmU9T25lLUNsaWNrXCIsXHJcbiAgICB9LFxyXG4gIH07XHJcblxyXG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlcHMuc2VuZChhcGlLZXksIGVtYWlsKTtcclxuICBpZiAocmVzdWx0Lm9rKSB7XHJcbiAgICBhd2FpdCBzdG9yZS5yZWNvcmREZWxpdmVyeSh7XHJcbiAgICAgIG5vdGlmaWNhdGlvbklkOiBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQsXHJcbiAgICAgIHVzZXJJZDogbm90aWZpY2F0aW9uLnVzZXJJZCxcclxuICAgICAgc3RhdHVzOiBcInNlbnRcIixcclxuICAgICAgZXJyb3I6IG51bGwsXHJcbiAgICB9KTtcclxuICAgIHJldHVybiB7IHNlbnQ6IDEsIGZhaWxlZDogMCwgc2tpcHBlZDogZmFsc2UgfTtcclxuICB9XHJcblxyXG4gIGF3YWl0IHN0b3JlLnJlY29yZERlbGl2ZXJ5KHtcclxuICAgIG5vdGlmaWNhdGlvbklkOiBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQsXHJcbiAgICB1c2VySWQ6IG5vdGlmaWNhdGlvbi51c2VySWQsXHJcbiAgICBzdGF0dXM6IFwiZmFpbGVkXCIsXHJcbiAgICBlcnJvcjogcmVzdWx0LmVycm9yID8/IFwidW5rbm93bl9lcnJvclwiLFxyXG4gIH0pO1xyXG4gIHJldHVybiB7IHNlbnQ6IDAsIGZhaWxlZDogMSwgc2tpcHBlZDogZmFsc2UsIHJlYXNvbjogcmVzdWx0LmVycm9yIH07XHJcbn1cclxuXHJcbi8vLyBUaGUgdW5zdWJzY3JpYmUgcm91dGU6IGEgY2xpY2sgZnJvbSBhIG1haWwgY2xpZW50LCB3aXRoIG5vIHNlc3Npb24uXHJcbmV4cG9ydCBhc3luYyBmdW5jdGlvbiBoYW5kbGVVbnN1YnNjcmliZShcclxuICByZXE6IFJlcXVlc3QsXHJcbiAgZGVwczogUGljazxFbWFpbERlcHMsIFwiZW52XCIgfCBcInN0b3JlXCIgfCBcInVuc3Vic2NyaWJlVG9rZW5cIj4sXHJcbik6IFByb21pc2U8UmVzcG9uc2U+IHtcclxuICBjb25zdCB1cmwgPSBuZXcgVVJMKHJlcS51cmwpO1xyXG4gIGNvbnN0IHVzZXJJZCA9IHVybC5zZWFyY2hQYXJhbXMuZ2V0KFwidXNlcl9pZFwiKSA/PyBcIlwiO1xyXG4gIGNvbnN0IHRva2VuID0gdXJsLnNlYXJjaFBhcmFtcy5nZXQoXCJ0b2tlblwiKSA/PyBcIlwiO1xyXG4gIGNvbnN0IHNlY3JldCA9IGRlcHMuZW52KFwiRU1BSUxfV0VCSE9PS19TRUNSRVRcIikgPz8gXCJcIjtcclxuXHJcbiAgY29uc3QgdmFsaWQgPSAvXlswLTlhLWYtXXszNn0kL2kudGVzdCh1c2VySWQpICYmXHJcbiAgICBzZWNyZXQubGVuZ3RoID4gMCAmJlxyXG4gICAgdG9rZW5zRXF1YWwodG9rZW4sIGF3YWl0IGRlcHMudW5zdWJzY3JpYmVUb2tlbih1c2VySWQsIHNlY3JldCkpO1xyXG4gIGlmICghdmFsaWQpIHtcclxuICAgIHJldHVybiBuZXcgUmVzcG9uc2UoXHJcbiAgICAgICc8aHRtbD48Ym9keSBkaXI9XCJydGxcIj48cD7Ysdin2KjYtyDYutmK2LEg2LXYp9mE2K08L3A+PC9ib2R5PjwvaHRtbD4nLFxyXG4gICAgICB7IHN0YXR1czogNDAwLCBoZWFkZXJzOiB7IFwiQ29udGVudC1UeXBlXCI6IFwidGV4dC9odG1sOyBjaGFyc2V0PXV0Zi04XCIgfSB9LFxyXG4gICAgKTtcclxuICB9XHJcblxyXG4gIGNvbnN0IGRvbmUgPSBhd2FpdCBkZXBzLnN0b3JlLnNldEVtYWlsRGlzYWJsZWQodXNlcklkKTtcclxuICBjb25zdCBhcmFiaWMgPSB3YW50c0FyYWJpYyhcclxuICAgIChhd2FpdCBkZXBzLnN0b3JlLnJlYWRDdXN0b21lcih1c2VySWQpKT8ubGFuZ3VhZ2UgPz8gbnVsbCxcclxuICApO1xyXG4gIGNvbnN0IG1lc3NhZ2UgPSBkb25lXHJcbiAgICA/IGFyYWJpY1xyXG4gICAgICA/IFwi2KrZhSDYpdmK2YLYp9mBINix2LPYp9im2YQg2KfZhNio2LHZitivINmE2YfYsNinINin2YTYrdiz2KfYqC5cIlxyXG4gICAgICA6IFwiRS1tYWlscyBhcmUgb2ZmIGZvciB0aGlzIGFjY291bnQuXCJcclxuICAgIDogYXJhYmljXHJcbiAgICA/IFwi2YTZhSDZitiq2YUg2KfZhNi52KvZiNixINi52YTZiSDYp9mE2K3Ys9in2KguXCJcclxuICAgIDogXCJUaGF0IGFjY291bnQgd2FzIG5vdCBmb3VuZC5cIjtcclxuICByZXR1cm4gbmV3IFJlc3BvbnNlKFxyXG4gICAgYDxodG1sPjxib2R5IGRpcj1cIiR7XHJcbiAgICAgIGFyYWJpYyA/IFwicnRsXCIgOiBcImx0clwiXHJcbiAgICB9XCI+PHA+JHttZXNzYWdlfTwvcD48L2JvZHk+PC9odG1sPmAsXHJcbiAgICB7XHJcbiAgICAgIHN0YXR1czogZG9uZSA/IDIwMCA6IDQwNCxcclxuICAgICAgaGVhZGVyczogeyBcIkNvbnRlbnQtVHlwZVwiOiBcInRleHQvaHRtbDsgY2hhcnNldD11dGYtOFwiIH0sXHJcbiAgICB9LFxyXG4gICk7XHJcbn1cclxuXHJcbi8vLyBUaGUgU3VwYWJhc2Ugc2lkZSBvZiB0aGUgaGFuZGxlci5cclxuLy8vXHJcbi8vLyBUaGUgc2VydmljZSByb2xlIGtleSBieXBhc3NlcyByb3cgbGV2ZWwgc2VjdXJpdHksIHdoaWNoIGlzIHdoYXQgYSBkZWxpdmVyeVxyXG4vLy8gbmVlZHM6IHRoZSByb3cgb2YgdGhlIGN1c3RvbWVyIGlzIHJlYWQgd2l0aG91dCB0aGVpciBzZXNzaW9uLCBhbmQgdGhlIGxvZ1xyXG4vLy8gaXMgd3JpdHRlbiB3aXRob3V0IG9uZS4gVGhlIGFkZHJlc3MgY29tZXMgZnJvbSB0aGUgcHJvZmlsZSB0aGUgY3VzdG9tZXJcclxuLy8vIHNpZ25lZCB1cCB3aXRoLlxyXG5leHBvcnQgZnVuY3Rpb24gY3JlYXRlU3VwYWJhc2VTdG9yZShcclxuICB1cmw6IHN0cmluZyxcclxuICBzZXJ2aWNlUm9sZUtleTogc3RyaW5nLFxyXG4pOiBFbWFpbFN0b3JlIHtcclxuICBjb25zdCBjbGllbnQgPSBjcmVhdGVDbGllbnQodXJsLCBzZXJ2aWNlUm9sZUtleSwge1xyXG4gICAgYXV0aDogeyBwZXJzaXN0U2Vzc2lvbjogZmFsc2UgfSxcclxuICB9KTtcclxuXHJcbiAgcmV0dXJuIHtcclxuICAgIGFzeW5jIHJlYWRDdXN0b21lcih1c2VySWQ6IHN0cmluZykge1xyXG4gICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBjbGllbnRcclxuICAgICAgICAuZnJvbShcInByb2ZpbGVzXCIpXHJcbiAgICAgICAgLnNlbGVjdChcImVtYWlsLCBsYW5ndWFnZSwgZnVsbF9uYW1lXCIpXHJcbiAgICAgICAgLmVxKFwiaWRcIiwgdXNlcklkKVxyXG4gICAgICAgIC5tYXliZVNpbmdsZSgpO1xyXG4gICAgICBpZiAoZXJyb3IpIHRocm93IG5ldyBFcnJvcihgcmVhZCBjdXN0b21lcjogJHtlcnJvci5tZXNzYWdlfWApO1xyXG4gICAgICBpZiAoIWRhdGEpIHJldHVybiBudWxsO1xyXG4gICAgICByZXR1cm4ge1xyXG4gICAgICAgIGFkZHJlc3M6IChkYXRhLmVtYWlsID8/IFwiXCIpLnRyaW0oKSxcclxuICAgICAgICBsYW5ndWFnZTogKGRhdGEubGFuZ3VhZ2UgYXMgc3RyaW5nIHwgbnVsbCkgPz8gbnVsbCxcclxuICAgICAgICBmdWxsTmFtZTogKGRhdGEuZnVsbF9uYW1lIGFzIHN0cmluZyB8IG51bGwpID8/IG51bGwsXHJcbiAgICAgIH07XHJcbiAgICB9LFxyXG5cclxuICAgIGFzeW5jIHJlYWRQcmVmZXJlbmNlcyh1c2VySWQ6IHN0cmluZykge1xyXG4gICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBjbGllbnRcclxuICAgICAgICAuZnJvbShcIm5vdGlmaWNhdGlvbl9wcmVmZXJlbmNlc1wiKVxyXG4gICAgICAgIC5zZWxlY3QoXCJlbWFpbF9lbmFibGVkLCBvcmRlcl9zdGF0dXMsIHByb21vLCBsb3lhbHR5LCBzeXN0ZW1cIilcclxuICAgICAgICAuZXEoXCJ1c2VyX2lkXCIsIHVzZXJJZClcclxuICAgICAgICAubWF5YmVTaW5nbGUoKTtcclxuICAgICAgaWYgKGVycm9yKSB0aHJvdyBuZXcgRXJyb3IoYHJlYWQgcHJlZmVyZW5jZXM6ICR7ZXJyb3IubWVzc2FnZX1gKTtcclxuICAgICAgaWYgKCFkYXRhKSByZXR1cm4gbnVsbDtcclxuICAgICAgcmV0dXJuIHtcclxuICAgICAgICBlbWFpbEVuYWJsZWQ6IGRhdGEuZW1haWxfZW5hYmxlZCA9PT0gdHJ1ZSxcclxuICAgICAgICBvcmRlclN0YXR1czogZGF0YS5vcmRlcl9zdGF0dXMgIT09IGZhbHNlLFxyXG4gICAgICAgIHByb21vOiBkYXRhLnByb21vICE9PSBmYWxzZSxcclxuICAgICAgICBsb3lhbHR5OiBkYXRhLmxveWFsdHkgIT09IGZhbHNlLFxyXG4gICAgICAgIHN5c3RlbTogZGF0YS5zeXN0ZW0gIT09IGZhbHNlLFxyXG4gICAgICB9O1xyXG4gICAgfSxcclxuXHJcbiAgICBhc3luYyByZWNvcmREZWxpdmVyeShkZWxpdmVyeTogRW1haWxEZWxpdmVyeVJlY29yZCkge1xyXG4gICAgICBjb25zdCB7IGVycm9yIH0gPSBhd2FpdCBjbGllbnQuZnJvbShcImVtYWlsX2RlbGl2ZXJpZXNcIikuaW5zZXJ0KHtcclxuICAgICAgICBub3RpZmljYXRpb25faWQ6IGRlbGl2ZXJ5Lm5vdGlmaWNhdGlvbklkLFxyXG4gICAgICAgIHVzZXJfaWQ6IGRlbGl2ZXJ5LnVzZXJJZCxcclxuICAgICAgICBzdGF0dXM6IGRlbGl2ZXJ5LnN0YXR1cyxcclxuICAgICAgICBlcnJvcjogZGVsaXZlcnkuZXJyb3IsXHJcbiAgICAgIH0pO1xyXG4gICAgICBpZiAoZXJyb3IpIHtcclxuICAgICAgICAvLyBUaGUgbG9nIGlzIGEgZGlhZ25vc3RpYywgbmV2ZXIgYSByZWFzb24gdG8gZmFpbCB0aGUgZGVsaXZlcnkuXHJcbiAgICAgICAgY29uc29sZS5lcnJvcihcImVtYWlsIGRlbGl2ZXJ5IGxvZyBmYWlsZWQ6XCIsIGVycm9yLm1lc3NhZ2UpO1xyXG4gICAgICB9XHJcbiAgICB9LFxyXG5cclxuICAgIGFzeW5jIHJlYWRNYXJrZXRpbmdSZWNpcGllbnQobm90aWZpY2F0aW9uSWQpIHtcclxuICAgICAgY29uc3QgeyBkYXRhLCBlcnJvciB9ID0gYXdhaXQgKGNsaWVudCBhcyBhbnkpXHJcbiAgICAgICAgLnNjaGVtYShcIm1hcmtldGluZ1wiKVxyXG4gICAgICAgIC5mcm9tKFwiY2FtcGFpZ25fcmVjaXBpZW50c1wiKVxyXG4gICAgICAgIC5zZWxlY3QoXCJjaGFubmVsLCBwdXJwb3NlXCIpXHJcbiAgICAgICAgLmVxKFwibm90aWZpY2F0aW9uX2lkXCIsIG5vdGlmaWNhdGlvbklkKVxyXG4gICAgICAgIC5tYXliZVNpbmdsZSgpO1xyXG4gICAgICBpZiAoZXJyb3IgfHwgIWRhdGEpIHJldHVybiBudWxsO1xyXG4gICAgICByZXR1cm4geyBjaGFubmVsOiBkYXRhLmNoYW5uZWwsIHB1cnBvc2U6IGRhdGEucHVycG9zZSB9O1xyXG4gICAgfSxcclxuXHJcbiAgICBhc3luYyByZWFkTWFya2V0aW5nQ29uc2VudCh1c2VySWQsIGNoYW5uZWwsIHB1cnBvc2UpIHtcclxuICAgICAgY29uc3QgeyBkYXRhLCBlcnJvciB9ID0gYXdhaXQgKGNsaWVudCBhcyBhbnkpXHJcbiAgICAgICAgLnNjaGVtYShcIm1hcmtldGluZ1wiKVxyXG4gICAgICAgIC5mcm9tKFwiY29uc2VudF9zdGF0ZXNcIilcclxuICAgICAgICAuc2VsZWN0KFwic3RhdHVzXCIpXHJcbiAgICAgICAgLmVxKFwidXNlcl9pZFwiLCB1c2VySWQpXHJcbiAgICAgICAgLmVxKFwiY2hhbm5lbFwiLCBjaGFubmVsKVxyXG4gICAgICAgIC5lcShcInB1cnBvc2VcIiwgcHVycG9zZSlcclxuICAgICAgICAubWF5YmVTaW5nbGUoKTtcclxuICAgICAgaWYgKGVycm9yKSByZXR1cm4geyBzdGF0dXM6IFwibWlzc2luZ1wiIGFzIGNvbnN0IH07XHJcbiAgICAgIGlmICghZGF0YSkgcmV0dXJuIHsgc3RhdHVzOiBcIm1pc3NpbmdcIiBhcyBjb25zdCB9O1xyXG4gICAgICByZXR1cm4geyBzdGF0dXM6IGRhdGEuc3RhdHVzID09PSBcImdyYW50ZWRcIiA/IFwiZ3JhbnRlZFwiIDogXCJyZXZva2VkXCIgfTtcclxuICAgIH0sXHJcblxyXG4gICAgYXN5bmMgcmVhZFZlcmlmaWVkRW1haWwodXNlcklkOiBzdHJpbmcpIHtcclxuICAgICAgY29uc3QgeyBkYXRhOiBwcm9maWxlRGF0YSwgZXJyb3I6IHByb2ZpbGVFcnJvciB9ID0gYXdhaXQgY2xpZW50XHJcbiAgICAgICAgLmZyb20oXCJwcm9maWxlc1wiKVxyXG4gICAgICAgIC5zZWxlY3QoXCJlbWFpbFwiKVxyXG4gICAgICAgIC5lcShcImlkXCIsIHVzZXJJZClcclxuICAgICAgICAubWF5YmVTaW5nbGUoKTtcclxuICAgICAgaWYgKHByb2ZpbGVFcnJvciB8fCAhcHJvZmlsZURhdGEpIHJldHVybiBudWxsO1xyXG4gICAgICBjb25zdCBwcm9maWxlRW1haWwgPSAoKHByb2ZpbGVEYXRhIGFzIGFueSkuZW1haWwgPz8gXCJcIikudHJpbSgpO1xyXG4gICAgICB0cnkge1xyXG4gICAgICAgIGNvbnN0IHsgZGF0YTogdXNlckRhdGEsIGVycm9yOiB1c2VyRXJyb3IgfSA9IGF3YWl0IChjbGllbnQgYXMgYW55KS5hdXRoXHJcbiAgICAgICAgICAuYWRtaW4uZ2V0VXNlckJ5SWQodXNlcklkKTtcclxuICAgICAgICBpZiAodXNlckVycm9yIHx8ICF1c2VyRGF0YT8udXNlcikgcmV0dXJuIG51bGw7XHJcbiAgICAgICAgY29uc3QgYXV0aEVtYWlsID0gKCh1c2VyRGF0YS51c2VyLmVtYWlsID8/IFwiXCIpIGFzIHN0cmluZykudHJpbSgpO1xyXG4gICAgICAgIGNvbnN0IGNvbmZpcm1lZCA9ICh1c2VyRGF0YS51c2VyIGFzIGFueSkuZW1haWxfY29uZmlybWVkX2F0ICE9IG51bGw7XHJcbiAgICAgICAgcmV0dXJuIHtcclxuICAgICAgICAgIGFkZHJlc3M6IHByb2ZpbGVFbWFpbCxcclxuICAgICAgICAgIGF1dGhFbWFpbDogYXV0aEVtYWlsIHx8IG51bGwsXHJcbiAgICAgICAgICB2ZXJpZmllZDogY29uZmlybWVkLFxyXG4gICAgICAgICAgbWF0Y2hlc1Byb2ZpbGU6XHJcbiAgICAgICAgICAgIGF1dGhFbWFpbC50b0xvd2VyQ2FzZSgpID09PSBwcm9maWxlRW1haWwudG9Mb3dlckNhc2UoKSAmJlxyXG4gICAgICAgICAgICBwcm9maWxlRW1haWwgIT09IFwiXCIsXHJcbiAgICAgICAgfTtcclxuICAgICAgfSBjYXRjaCB7XHJcbiAgICAgICAgcmV0dXJuIG51bGw7XHJcbiAgICAgIH1cclxuICAgIH0sXHJcblxyXG4gICAgYXN5bmMgc2V0RW1haWxEaXNhYmxlZCh1c2VySWQ6IHN0cmluZykge1xyXG4gICAgICAvLyBBIGRlZmluZXIgZnVuY3Rpb24sIGJlY2F1c2UgdGhlIHZpZXcgb2YgdGhlIHByZWZlcmVuY2VzIGlzIHJlYWQtb25seVxyXG4gICAgICAvLyBmb3IgYW55dGhpbmcgdGhhdCBoYXMgbm8gc2Vzc2lvbi5cclxuICAgICAgY29uc3QgeyBkYXRhLCBlcnJvciB9ID0gYXdhaXQgY2xpZW50LnJwYyhcInVuc3Vic2NyaWJlX2VtYWlsXCIsIHtcclxuICAgICAgICBwX3VzZXJfaWQ6IHVzZXJJZCxcclxuICAgICAgfSk7XHJcbiAgICAgIGlmIChlcnJvcikge1xyXG4gICAgICAgIGNvbnNvbGUuZXJyb3IoXCJlbWFpbCB1bnN1YnNjcmliZSBmYWlsZWQ6XCIsIGVycm9yLm1lc3NhZ2UpO1xyXG4gICAgICAgIHJldHVybiBmYWxzZTtcclxuICAgICAgfVxyXG4gICAgICByZXR1cm4gZGF0YSA9PT0gdHJ1ZTtcclxuICAgIH0sXHJcbiAgfTtcclxufVxyXG5cclxuZnVuY3Rpb24ganNvblJlc3BvbnNlKFxyXG4gIGJvZHk6IHVua25vd24sXHJcbiAgc3RhdHVzID0gMjAwLFxyXG4gIGhlYWRlcnM6IEhlYWRlcnNJbml0ID0ge30sXHJcbik6IFJlc3BvbnNlIHtcclxuICByZXR1cm4gbmV3IFJlc3BvbnNlKEpTT04uc3RyaW5naWZ5KGJvZHkpLCB7XHJcbiAgICBzdGF0dXMsXHJcbiAgICBoZWFkZXJzOiB7XHJcbiAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxyXG4gICAgICAuLi5PYmplY3QuZnJvbUVudHJpZXMobmV3IEhlYWRlcnMoaGVhZGVycykpLFxyXG4gICAgfSxcclxuICB9KTtcclxufVxyXG5cclxuZnVuY3Rpb24gZmFpbChjb2RlOiBzdHJpbmcsIHN0YXR1czogbnVtYmVyLCBkZXRhaWw/OiBzdHJpbmcpOiBSZXNwb25zZSB7XHJcbiAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBjb2RlLCBkZXRhaWw6IGRldGFpbCA/PyBudWxsIH0sIHN0YXR1cyk7XHJcbn1cclxuXHJcbi8vLyBUaGUgZW50cnkgcG9pbnQgb2YgdGhlIGZ1bmN0aW9uLlxyXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gaGFuZGxlRW1haWxSZXF1ZXN0KFxyXG4gIHJlcTogUmVxdWVzdCxcclxuICBkZXBzPzogUGFydGlhbDxFbWFpbERlcHM+LFxyXG4pOiBQcm9taXNlPFJlc3BvbnNlPiB7XHJcbiAgaWYgKHJlcS5tZXRob2QgIT09IFwiUE9TVFwiKSB7XHJcbiAgICByZXR1cm4gZmFpbChcIm1ldGhvZF9ub3RfYWxsb3dlZFwiLCA0MDUpO1xyXG4gIH1cclxuXHJcbiAgY29uc3QgZW52ID0gZGVwcz8uZW52ID8/ICgobmFtZTogc3RyaW5nKSA9PiBEZW5vLmVudi5nZXQobmFtZSkpO1xyXG4gIGNvbnN0IGV4cGVjdGVkID0gZW52KFwiRU1BSUxfV0VCSE9PS19TRUNSRVRcIikgPz8gXCJcIjtcclxuICBjb25zdCBwcm92aWRlZCA9IHJlcS5oZWFkZXJzLmdldChcIngtZW1haWwtc2VjcmV0XCIpID8/IFwiXCI7XHJcbiAgaWYgKCFleHBlY3RlZCB8fCBwcm92aWRlZCAhPT0gZXhwZWN0ZWQpIHtcclxuICAgIHJldHVybiBmYWlsKFwidW5hdXRob3JpemVkXCIsIDQwMSk7XHJcbiAgfVxyXG5cclxuICBsZXQgYm9keTogYW55ID0gbnVsbDtcclxuICB0cnkge1xyXG4gICAgYm9keSA9IGF3YWl0IHJlcS5qc29uKCk7XHJcbiAgfSBjYXRjaCB7XHJcbiAgICByZXR1cm4gZmFpbChcImludmFsaWRfanNvblwiLCA0MDApO1xyXG4gIH1cclxuXHJcbiAgY29uc3Qgbm90aWZpY2F0aW9uID0gcGFyc2VFbWFpbE5vdGlmaWNhdGlvbihcclxuICAgIGJvZHksXHJcbiAgICBzdG9yYWdlSG9zdE9mKGVudihcIlNVUEFCQVNFX1VSTFwiKSksXHJcbiAgKTtcclxuICBpZiAoIW5vdGlmaWNhdGlvbikge1xyXG4gICAgcmV0dXJuIGZhaWwoXCJpbnZhbGlkX3BheWxvYWRcIiwgNDAwKTtcclxuICB9XHJcblxyXG4gIGNvbnN0IHN0b3JlID0gZGVwcz8uc3RvcmUgPz9cclxuICAgIGNyZWF0ZVN1cGFiYXNlU3RvcmUoXHJcbiAgICAgIGVudihcIlNVUEFCQVNFX1VSTFwiKSA/PyBcIlwiLFxyXG4gICAgICBlbnYoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpID8/IFwiXCIsXHJcbiAgICApO1xyXG5cclxuICBjb25zdCByZXNvbHZlZDogRW1haWxEZXBzID0ge1xyXG4gICAgZW52LFxyXG4gICAgZmV0Y2g6IGRlcHM/LmZldGNoID8/IGZldGNoLFxyXG4gICAgc3RvcmUsXHJcbiAgICBzZW5kOiBkZXBzPy5zZW5kID8/XHJcbiAgICAgICgoYXBpS2V5LCBlbWFpbCkgPT4gc2VuZEVtYWlsKGFwaUtleSwgZW1haWwsIGRlcHM/LmZldGNoID8/IGZldGNoKSksXHJcbiAgICB1bnN1YnNjcmliZVRva2VuOiBkZXBzPy51bnN1YnNjcmliZVRva2VuID8/XHJcbiAgICAgICgodXNlcklkLCBzZWNyZXQpID0+IHVuc3Vic2NyaWJlVG9rZW5Gb3IodXNlcklkLCBzZWNyZXQpKSxcclxuICB9O1xyXG5cclxuICB0cnkge1xyXG4gICAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlckVtYWlsKG5vdGlmaWNhdGlvbiwgcmVzb2x2ZWQsIHJlcS51cmwpO1xyXG4gICAgY29uc29sZS5sb2coXHJcbiAgICAgIGBlbWFpbCAke25vdGlmaWNhdGlvbi5ub3RpZmljYXRpb25JZH0gLT4gc2VudD0ke3Jlc3VsdC5zZW50fSBmYWlsZWQ9JHtyZXN1bHQuZmFpbGVkfSBza2lwcGVkPSR7XHJcbiAgICAgICAgcmVzdWx0LnNraXBwZWQgPyAxIDogMFxyXG4gICAgICB9YCxcclxuICAgICk7XHJcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKHJlc3VsdCk7XHJcbiAgfSBjYXRjaCAoZXJyb3IpIHtcclxuICAgIGNvbnN0IG1lc3NhZ2UgPSBlcnJvciBpbnN0YW5jZW9mIEVycm9yID8gZXJyb3IubWVzc2FnZSA6IFN0cmluZyhlcnJvcik7XHJcbiAgICBjb25zb2xlLmVycm9yKFwiZW1haWwgZGVsaXZlcnkgZmFpbGVkOlwiLCBtZXNzYWdlKTtcclxuICAgIC8vIFRoZSBub3RpZmljYXRpb24gaXRzZWxmIGlzIGFscmVhZHkgc3RvcmVkLCBzbyBhIGZhaWx1cmUgaGVyZSBpcyBub3QgYW5cclxuICAgIC8vIGVycm9yIG9mIHRoZSBjYWxsZXI6IHRoZSBkYXRhYmFzZSBtdXN0IG5vdCByZXRyeSBpdCBmb3JldmVyLlxyXG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7IHNlbnQ6IDAsIGZhaWxlZDogMCwgc2tpcHBlZDogdHJ1ZSwgcmVhc29uOiBtZXNzYWdlIH0pO1xyXG4gIH1cclxufVxyXG5cclxuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLCtDQUErQztBQUMvQyxFQUFFO0FBQ0YseUVBQXlFO0FBQ3pFLDZCQUE2QjtBQUM3QixFQUFFO0FBQ0YsdURBQXVEO0FBQ3ZELDZFQUE2RTtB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
// denoCacheMetadata=7608559778547642523,10002067808307104012