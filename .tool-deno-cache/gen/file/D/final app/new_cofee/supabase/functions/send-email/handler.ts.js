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
  const appUrl = invitationBaseUrl(env("ADMIN_APP_URL")) ?? sameOriginAppUrl ?? invitationBaseUrl(req.headers.get("referer") ?? undefined) ?? originUrl;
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
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9zZW5kLWVtYWlsL2hhbmRsZXIudHMiXSwic291cmNlc0NvbnRlbnQiOlsiLy8gU3VwYWJhc2UgRWRnZSBGdW5jdGlvbjogc2VuZC1lbWFpbCDigJQgaGFuZGxlclxuLy9cbi8vIFNlbmRzIG9uZSBpbi1hcHAgbm90aWZpY2F0aW9uIHRvIHRoZSBlLW1haWwgYWRkcmVzcyBvZiB0aGUgY3VzdG9tZXIgaXRcbi8vIGJlbG9uZ3MgdG8sIHRocm91Z2ggQnJldm8uXG4vL1xuLy8gVGhlIGNhbGxlciBpcyB0aGUgZGF0YWJhc2UsIG5vdCB0aGUgYXBwOiB0aGUgdHJpZ2dlclxuLy8gZW5nYWdlbWVudC5kaXNwYXRjaF9lbWFpbF9ub3RpZmljYXRpb24oKSBxdWV1ZXMgdGhlIHJlcXVlc3QgdGhyb3VnaCBwZ19uZXRcbi8vIHdoZW4gYSByb3cgaXMgaW5zZXJ0ZWQgaW50byBlbmdhZ2VtZW50Lm5vdGlmaWNhdGlvbnMsIGV4YWN0bHkgbGlrZSB0aGUgcHVzaFxuLy8gdHJpZ2dlciBkb2VzLiBCZWNhdXNlIHRoZSBjYWxsZXIgaXMgbm90IGEgc2lnbmVkLWluIGN1c3RvbWVyLCB0aGUgZnVuY3Rpb25cbi8vIGlzIGRlcGxveWVkIHdpdGggLS1uby12ZXJpZnktand0IGFuZCBjaGVja3MgYSBzaGFyZWQgc2VjcmV0IGluc3RlYWQuXG4vL1xuLy8gVGhlIGluLWFwcCByZWNvcmQgc3RheXMgdGhlIHNvdXJjZSBvZiB0cnV0aC4gV2hlbiB0aGUgbWFpbCBjYW5ub3QgZ28gb3V0IHRoZVxuLy8gY3VzdG9tZXIgc3RpbGwgZmluZHMgdGhlIG1lc3NhZ2UgaW4gdGhlIGFwcCBhbmQgZW5nYWdlbWVudC5lbWFpbF9kZWxpdmVyaWVzXG4vLyBrZWVwcyB0aGUgcmVhc29uLlxuLy9cbi8vIE5vdGhpbmcgYWJvdXQgYSBjdXN0b21lciBpcyB3cml0dGVuIHRvIHRoZSBjb25zb2xlOiBubyBhZGRyZXNzLCBubyBwcm92aWRlclxuLy8ga2V5LiBUaGUgbG9nIGxpbmUgY2FycmllcyB0aGUgbm90aWZpY2F0aW9uIGlkIGFuZCB0aGUgY291bnRzIG9ubHkuXG4vL1xuLy8gU2VjcmV0cyAoc2V0IHRoZW0gd2l0aCBgc3VwYWJhc2Ugc2VjcmV0cyBzZXRgKTpcbi8vICAgRU1BSUxfV0VCSE9PS19TRUNSRVQgLSBzaGFyZWQgd2l0aCB0aGUgZGF0YWJhc2UgdHJpZ2dlciAoa2VwdCBpbiBWYXVsdCB0b28pXG4vLyAgIEJSRVZPX0FQSV9LRVkgICAgICAgIC0gdGhlIHJlc3RyaWN0ZWQgdHJhbnNhY3Rpb25hbC1lbWFpbCBBUEkga2V5XG4vLyAgIEVNQUlMX0ZST00gICAgICAgICAgIC0gdGhlIHZlcmlmaWVkIHNlbmRlciwgZS5nLiBcIk5ldyBDb2ZmZWUgPG1haWxAZG9tYWluPlwiXG4vLyAgIEVNQUlMX1JFUExZX1RPICAgICAgIC0gb3B0aW9uYWwsIHdoZXJlIGEgcmVwbHkgZ29lc1xuXG5pbXBvcnQgeyBjcmVhdGVDbGllbnQgfSBmcm9tIFwiaHR0cHM6Ly9lc20uc2gvQHN1cGFiYXNlL3N1cGFiYXNlLWpzQDJcIjtcbmltcG9ydCB7XG4gIHR5cGUgQnJldm9FbWFpbCxcbiAgdHlwZSBCcmV2b1Jlc3VsdCxcbiAgc2VuZEVtYWlsLFxufSBmcm9tIFwiLi4vX3NoYXJlZC9icmV2by50c1wiO1xuaW1wb3J0IHtcbiAgdHlwZSBSZXNlbmRFbWFpbCxcbiAgdHlwZSBSZXNlbmRSZXN1bHQsXG4gIHNlbmRFbWFpbCBhcyBzZW5kV2l0aFJlc2VuZCxcbn0gZnJvbSBcIi4uL19zaGFyZWQvcmVzZW5kLnRzXCI7XG5pbXBvcnQgeyBwdWJsaWNJbWFnZVVybE9mLCBzdG9yYWdlSG9zdE9mIH0gZnJvbSBcIi4uL19zaGFyZWQvc3RvcmFnZV91cmwudHNcIjtcbmltcG9ydCB7IFdlYmhvb2sgfSBmcm9tIFwiaHR0cHM6Ly9lc20uc2gvc3RhbmRhcmR3ZWJob29rc0AxLjAuMFwiO1xuXG50eXBlIEF1dGhIb29rUGF5bG9hZCA9IHtcbiAgdXNlcj86IHsgZW1haWw/OiBzdHJpbmc7IHVzZXJfbWV0YWRhdGE/OiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiB9O1xuICBlbWFpbF9kYXRhPzoge1xuICAgIHRva2VuPzogc3RyaW5nO1xuICAgIHRva2VuX2hhc2g/OiBzdHJpbmc7XG4gICAgcmVkaXJlY3RfdG8/OiBzdHJpbmc7XG4gICAgc2l0ZV91cmw/OiBzdHJpbmc7XG4gICAgZW1haWxfYWN0aW9uX3R5cGU/OiBzdHJpbmc7XG4gIH07XG59O1xuXG5jb25zdCBhdXRoRW1haWxUZW1wbGF0ZXM6IFJlY29yZDxcbiAgc3RyaW5nLFxuICB7IHN1YmplY3Q6IHN0cmluZzsgdGl0bGU6IHN0cmluZzsgdGV4dDogc3RyaW5nIH1cbj4gPSB7XG4gIHNpZ251cDoge1xuICAgIHN1YmplY3Q6IFwiTmV3IENvZmZlZSB8IENvbmZpcm0geW91ciBlbWFpbFwiLFxuICAgIHRpdGxlOiBcIkNvbmZpcm0geW91ciBlbWFpbFwiLFxuICAgIHRleHQ6IFwiRW50ZXIgdGhlIGNvZGUgYmVsb3cgaW4gdGhlIGFwcCB0byBmaW5pc2ggY3JlYXRpbmcgeW91ciBhY2NvdW50LlwiLFxuICB9LFxuICByZWNvdmVyeToge1xuICAgIHN1YmplY3Q6IFwiTmV3IENvZmZlZSB8IFJlc2V0IHlvdXIgcGFzc3dvcmRcIixcbiAgICB0aXRsZTogXCJSZXNldCB5b3VyIHBhc3N3b3JkXCIsXG4gICAgdGV4dDogXCJVc2UgdGhlIGxpbmsgYmVsb3cgdG8gY2hvb3NlIGEgbmV3IHBhc3N3b3JkLlwiLFxuICB9LFxuICBtYWdpY2xpbms6IHtcbiAgICBzdWJqZWN0OiBcIk5ldyBDb2ZmZWUgfCBTaWduIGluXCIsXG4gICAgdGl0bGU6IFwiU2lnbiBpbiB0byBOZXcgQ29mZmVlXCIsXG4gICAgdGV4dDogXCJVc2UgdGhlIG9uZS10aW1lIGNvZGUgb3Igc2lnbi1pbiBsaW5rIGJlbG93LlwiLFxuICB9LFxuICBlbWFpbDoge1xuICAgIHN1YmplY3Q6IFwiTmV3IENvZmZlZSB8IENvbmZpcm0geW91ciBlbWFpbFwiLFxuICAgIHRpdGxlOiBcIkNvbmZpcm0geW91ciBlbWFpbFwiLFxuICAgIHRleHQ6IFwiVXNlIHRoZSBjb2RlIG9yIGNvbmZpcm1hdGlvbiBsaW5rIGJlbG93IHRvIHZlcmlmeSB0aGlzIGFkZHJlc3MuXCIsXG4gIH0sXG4gIGludml0ZToge1xuICAgIHN1YmplY3Q6IFwiTmV3IENvZmZlZSB8IFlvdSBhcmUgaW52aXRlZFwiLFxuICAgIHRpdGxlOiBcIllvdSBhcmUgaW52aXRlZFwiLFxuICAgIHRleHQ6IFwiVXNlIHRoZSBsaW5rIGJlbG93IHRvIGFjY2VwdCB5b3VyIGludml0YXRpb24uXCIsXG4gIH0sXG4gIGVtYWlsX2NoYW5nZToge1xuICAgIHN1YmplY3Q6IFwiTmV3IENvZmZlZSB8IENvbmZpcm0geW91ciBuZXcgZW1haWxcIixcbiAgICB0aXRsZTogXCJDb25maXJtIHlvdXIgbmV3IGVtYWlsXCIsXG4gICAgdGV4dDogXCJVc2UgdGhlIGNvZGUgb3IgbGluayBiZWxvdyB0byBjb25maXJtIHRoaXMgY2hhbmdlLlwiLFxuICB9LFxuICByZWF1dGhlbnRpY2F0aW9uOiB7XG4gICAgc3ViamVjdDogXCJOZXcgQ29mZmVlIHwgVmVyaWZ5IHlvdXIgaWRlbnRpdHlcIixcbiAgICB0aXRsZTogXCJWZXJpZnkgeW91ciBpZGVudGl0eVwiLFxuICAgIHRleHQ6IFwiVXNlIHRoaXMgb25lLXRpbWUgY29kZSB0byB2ZXJpZnkgeW91ciBpZGVudGl0eS5cIixcbiAgfSxcbn07XG5cbmZ1bmN0aW9uIGVzY2FwZUF1dGhIdG1sKHZhbHVlOiBzdHJpbmcpOiBzdHJpbmcge1xuICByZXR1cm4gdmFsdWUucmVwbGFjZSgvWyY8PlwiJ10vZywgKGNoYXIpID0+XG4gICAgKHtcbiAgICAgIFwiJlwiOiBcIiZhbXA7XCIsXG4gICAgICBcIjxcIjogXCImbHQ7XCIsXG4gICAgICBcIj5cIjogXCImZ3Q7XCIsXG4gICAgICAnXCInOiBcIiZxdW90O1wiLFxuICAgICAgXCInXCI6IFwiJiMzOTtcIixcbiAgICB9KVtjaGFyXSEpO1xufVxuXG50eXBlIEVtYWlsRGVzaWduID0gUmVjb3JkPHN0cmluZywgc3RyaW5nPjtcbmNvbnN0IGRlZmF1bHRFbWFpbERlc2lnbjogRW1haWxEZXNpZ24gPSB7XG4gIGFwcE5hbWVBcjogXCLYutmK2YUg2YjYs9it2KhcIixcbiAgYXBwTmFtZUVuOiBcIkdoZW0gJiBTb2hvYlwiLFxuICBsb2dvVXJsOiBcIlwiLFxuICBsb2dvV2lkdGg6IFwiMTYwXCIsXG4gIGNhcmRSYWRpdXM6IFwiMThcIixcbiAgbGF5b3V0U3R5bGU6IFwiY2VudGVyZWRcIixcbiAgc2hvd0xvZ286IFwidHJ1ZVwiLFxuICBwcmltYXJ5Q29sb3I6IFwiIzA3OEE3NVwiLFxuICBidXR0b25Db2xvcjogXCIjMDc4QTc1XCIsXG4gIG90cENvZGVDb2xvcjogXCIjMDc4QTc1XCIsXG4gIGJhY2tncm91bmRDb2xvcjogXCIjRjNGNkY1XCIsXG4gIHN1cmZhY2VDb2xvcjogXCIjRkZGRkZGXCIsXG4gIHRleHRDb2xvcjogXCIjMTcyNTIyXCIsXG4gIGZvb3RlckFyOlxuICAgIFwiXFx1ezY0N31cXHV7NjMwfVxcdXs2NDd9XFx1ezIwfVxcdXs2MzF9XFx1ezYzM31cXHV7NjI3fVxcdXs2NDR9XFx1ezYyOX1cXHV7MjB9XFx1ezYyMn1cXHV7NjQ0fVxcdXs2NGF9XFx1ezYyOX1cXHV7MjB9XFx1ezY0NX1cXHV7NjQ2fVxcdXsyMH1cXHV7NGV9XFx1ezY1fVxcdXs3N31cXHV7MjB9XFx1ezQzfVxcdXs2Zn1cXHV7NjZ9XFx1ezY2fVxcdXs2NX1cXHV7NjV9XFx1ezJlfVwiLFxuICBmb290ZXJFbjogXCJUaGlzIGlzIGFuIGF1dG9tYXRlZCBtZXNzYWdlIGZyb20gTmV3IENvZmZlZS5cIixcbiAgc2lnbnVwU3ViamVjdEFyOlxuICAgIFwiXFx1ezYyYX1cXHV7NjIzfVxcdXs2NDN9XFx1ezY0YX1cXHV7NjJmfVxcdXsyMH1cXHV7NjI3fVxcdXs2NDR9XFx1ezYyOH1cXHV7NjMxfVxcdXs2NGF9XFx1ezYyZn1cXHV7MjB9XFx1ezYyN31cXHV7NjQ0fVxcdXs2MjV9XFx1ezY0NH1cXHV7NjQzfVxcdXs2MmF9XFx1ezYzMX1cXHV7NjQ4fVxcdXs2NDZ9XFx1ezY0YX1cXHV7MjB9XFx1ezdjfVxcdXsyMH1cXHV7NGV9XFx1ezY1fVxcdXs3N31cXHV7MjB9XFx1ezQzfVxcdXs2Zn1cXHV7NjZ9XFx1ezY2fVxcdXs2NX1cXHV7NjV9XCIsXG4gIHNpZ251cFRpdGxlQXI6XG4gICAgXCJcXHV7NjJhfVxcdXs2MjN9XFx1ezY0M31cXHV7NjRhfVxcdXs2MmZ9XFx1ezIwfVxcdXs2Mjh9XFx1ezYzMX1cXHV7NjRhfVxcdXs2MmZ9XFx1ezY0M31cXHV7MjB9XFx1ezYyN31cXHV7NjQ0fVxcdXs2MjV9XFx1ezY0NH1cXHV7NjQzfVxcdXs2MmF9XFx1ezYzMX1cXHV7NjQ4fVxcdXs2NDZ9XFx1ezY0YX1cIixcbiAgc2lnbnVwQm9keUFyOlxuICAgIFwiXFx1ezYyM31cXHV7NjJmfVxcdXs2MmV9XFx1ezY0NH1cXHV7MjB9XFx1ezYzMX1cXHV7NjQ1fVxcdXs2MzJ9XFx1ezIwfVxcdXs2Mjd9XFx1ezY0NH1cXHV7NjJhfVxcdXs2MmR9XFx1ezY0Mn1cXHV7NjQyfVxcdXsyMH1cXHV7NjI3fVxcdXs2NDR9XFx1ezYyYX1cXHV7NjI3fVxcdXs2NDR9XFx1ezY0YX1cXHV7MjB9XFx1ezY0MX1cXHV7NjRhfVxcdXsyMH1cXHV7NjI3fVxcdXs2NDR9XFx1ezYyYX1cXHV7NjM3fVxcdXs2Mjh9XFx1ezY0YX1cXHV7NjQyfVxcdXsyMH1cXHV7NjQ0fVxcdXs2MjV9XFx1ezY0M31cXHV7NjQ1fVxcdXs2Mjd9XFx1ezY0NH1cXHV7MjB9XFx1ezYyNX1cXHV7NjQ2fVxcdXs2MzR9XFx1ezYyN31cXHV7NjIxfVxcdXsyMH1cXHV7NjJkfVxcdXs2MzN9XFx1ezYyN31cXHV7NjI4fVxcdXs2NDN9XFx1ezJlfVwiLFxuICBzaWdudXBCb2R5RW46IFwiRW50ZXIgdGhlIGNvZGUgYmVsb3cgdG8gZmluaXNoIGNyZWF0aW5nIHlvdXIgYWNjb3VudC5cIixcbiAgc2lnbnVwU3ViamVjdEVuOiBcIk5ldyBDb2ZmZWUgfCBDb25maXJtIHlvdXIgZW1haWxcIixcbiAgc2lnbnVwVGl0bGVFbjogXCJDb25maXJtIHlvdXIgZW1haWxcIixcbiAgb3RwTGFiZWxBcjpcbiAgICBcIlxcdXs2MzF9XFx1ezY0NX1cXHV7NjMyfVxcdXsyMH1cXHV7NjI3fVxcdXs2NDR9XFx1ezYyYX1cXHV7NjJkfVxcdXs2NDJ9XFx1ezY0Mn1cIixcbiAgb3RwTGFiZWxFbjogXCJWZXJpZmljYXRpb24gY29kZVwiLFxufTtcblxuYXN5bmMgZnVuY3Rpb24gcmVhZEVtYWlsRGVzaWduKFxuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZCxcbiAgZmV0Y2hlcjogdHlwZW9mIGZldGNoLFxuKTogUHJvbWlzZTxFbWFpbERlc2lnbj4ge1xuICBjb25zdCB1cmwgPSBlbnYoXCJTVVBBQkFTRV9VUkxcIik/LnJlcGxhY2UoL1xcLyQvLCBcIlwiKTtcbiAgY29uc3Qga2V5ID0gZW52KFwiU1VQQUJBU0VfU0VSVklDRV9ST0xFX0tFWVwiKTtcbiAgaWYgKCF1cmwgfHwgIWtleSkgcmV0dXJuIGRlZmF1bHRFbWFpbERlc2lnbjtcbiAgdHJ5IHtcbiAgICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGZldGNoZXIoXG4gICAgICBgJHt1cmx9L3Jlc3QvdjEvZW1haWxfZGVzaWduX3NldHRpbmdzP2lkPWVxLmRlZmF1bHQmc2VsZWN0PWNvbmZpZ2AsXG4gICAgICB7IGhlYWRlcnM6IHsgYXBpa2V5OiBrZXksIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHtrZXl9YCB9IH0sXG4gICAgKTtcbiAgICBpZiAoIXJlc3BvbnNlLm9rKSByZXR1cm4gZGVmYXVsdEVtYWlsRGVzaWduO1xuICAgIGNvbnN0IHJvd3MgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XG4gICAgY29uc3Qgc3RvcmVkID0gQXJyYXkuaXNBcnJheShyb3dzKSAmJiByb3dzWzBdPy5jb25maWcgJiZcbiAgICAgICAgdHlwZW9mIHJvd3NbMF0uY29uZmlnID09PSBcIm9iamVjdFwiXG4gICAgICA/IHJvd3NbMF0uY29uZmlnIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+XG4gICAgICA6IHt9O1xuICAgIGNvbnN0IGRlc2lnbiA9IE9iamVjdC5mcm9tRW50cmllcyhcbiAgICAgIE9iamVjdC5lbnRyaWVzKGRlZmF1bHRFbWFpbERlc2lnbikubWFwKChcbiAgICAgICAgW25hbWUsIGZhbGxiYWNrXSxcbiAgICAgICkgPT4gW1xuICAgICAgICBuYW1lLFxuICAgICAgICB0eXBlb2Ygc3RvcmVkW25hbWVdID09PSBcInN0cmluZ1wiXG4gICAgICAgICAgPyAoc3RvcmVkW25hbWVdIGFzIHN0cmluZykuc2xpY2UoMCwgMjA0OClcbiAgICAgICAgICA6IGZhbGxiYWNrLFxuICAgICAgXSksXG4gICAgKTtcbiAgICBjb25zdCBhcHBSZXNwb25zZSA9IGF3YWl0IGZldGNoZXIoXG4gICAgICBgJHt1cmx9L3Jlc3QvdjEvYXBwX3NldHRpbmdzP2tleT1lcS5hcHBfZGVzaWduX3B1Ymxpc2hlZCZzZWxlY3Q9dmFsdWUmbGltaXQ9MWAsXG4gICAgICB7XG4gICAgICAgIGhlYWRlcnM6IHsgYXBpa2V5OiBrZXksIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHtrZXl9YCB9LFxuICAgICAgfSxcbiAgICApO1xuICAgIGlmIChhcHBSZXNwb25zZS5vaykge1xuICAgICAgY29uc3QgYXBwUm93cyA9IGF3YWl0IGFwcFJlc3BvbnNlLmpzb24oKTtcbiAgICAgIGNvbnN0IGFwcERlc2lnbiA9IEFycmF5LmlzQXJyYXkoYXBwUm93cykgJiYgYXBwUm93c1swXT8udmFsdWUgJiZcbiAgICAgICAgICB0eXBlb2YgYXBwUm93c1swXS52YWx1ZSA9PT0gXCJvYmplY3RcIlxuICAgICAgICA/IGFwcFJvd3NbMF0udmFsdWUgYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj5cbiAgICAgICAgOiB7fTtcbiAgICAgIGNvbnN0IHRoZW1lID0gYXBwRGVzaWduW1widGhlbWVcIl0gJiYgdHlwZW9mIGFwcERlc2lnbltcInRoZW1lXCJdID09PSBcIm9iamVjdFwiXG4gICAgICAgID8gYXBwRGVzaWduW1widGhlbWVcIl0gYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj5cbiAgICAgICAgOiB7fTtcbiAgICAgIGNvbnN0IGJyYW5kID0gdGhlbWVbXCJicmFuZFwiXSAmJiB0eXBlb2YgdGhlbWVbXCJicmFuZFwiXSA9PT0gXCJvYmplY3RcIlxuICAgICAgICA/IHRoZW1lW1wiYnJhbmRcIl0gYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj5cbiAgICAgICAgOiB7fTtcbiAgICAgIGNvbnN0IGFwcExvZ28gPSBicmFuZFtcImxvZ29fdXJsXCJdO1xuICAgICAgaWYgKFxuICAgICAgICAhZGVzaWduLmxvZ29VcmwgJiYgdHlwZW9mIGFwcExvZ28gPT09IFwic3RyaW5nXCIgJiZcbiAgICAgICAgL15odHRwczpcXC9cXC8vaS50ZXN0KGFwcExvZ28pXG4gICAgICApIGRlc2lnbi5sb2dvVXJsID0gYXBwTG9nby5zbGljZSgwLCAyMDQ4KTtcbiAgICAgIGNvbnN0IGFwcE5hbWVBciA9IGJyYW5kW1wibmFtZV9hclwiXTtcbiAgICAgIGNvbnN0IGFwcE5hbWVFbiA9IGJyYW5kW1wibmFtZV9lblwiXTtcbiAgICAgIGlmIChcbiAgICAgICAgZGVzaWduLmFwcE5hbWVBciA9PT0gZGVmYXVsdEVtYWlsRGVzaWduLmFwcE5hbWVBciAmJlxuICAgICAgICB0eXBlb2YgYXBwTmFtZUFyID09PSBcInN0cmluZ1wiXG4gICAgICApIGRlc2lnbi5hcHBOYW1lQXIgPSBhcHBOYW1lQXIuc2xpY2UoMCwgMTgwKTtcbiAgICAgIGlmIChcbiAgICAgICAgZGVzaWduLmFwcE5hbWVFbiA9PT0gZGVmYXVsdEVtYWlsRGVzaWduLmFwcE5hbWVFbiAmJlxuICAgICAgICB0eXBlb2YgYXBwTmFtZUVuID09PSBcInN0cmluZ1wiXG4gICAgICApIGRlc2lnbi5hcHBOYW1lRW4gPSBhcHBOYW1lRW4uc2xpY2UoMCwgMTgwKTtcbiAgICB9XG4gICAgcmV0dXJuIGRlc2lnbjtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIGRlZmF1bHRFbWFpbERlc2lnbjtcbiAgfVxufVxuXG5mdW5jdGlvbiBlbWFpbFNoZWxsSHRtbChcbiAgY29udGVudDogc3RyaW5nLFxuICBkZXNpZ246IEVtYWlsRGVzaWduLFxuICBkaXJlY3Rpb246IFwicnRsXCIgfCBcImx0clwiLFxuKTogc3RyaW5nIHtcbiAgY29uc3Qgc2FmZUNvbG9yID0gKG5hbWU6IHN0cmluZywgZmFsbGJhY2s6IHN0cmluZykgPT5cbiAgICAvXiNbMC05YS1mXXs2fSQvaS50ZXN0KGRlc2lnbltuYW1lXSA/PyBcIlwiKSA/IGRlc2lnbltuYW1lXSA6IGZhbGxiYWNrO1xuICBjb25zdCBsb2dvV2lkdGggPSBNYXRoLm1heChcbiAgICA0OCxcbiAgICBNYXRoLm1pbigzMjAsIE51bWJlci5wYXJzZUludChkZXNpZ24ubG9nb1dpZHRoID8/IFwiMTYwXCIpIHx8IDE2MCksXG4gICk7XG4gIGNvbnN0IHJhZGl1cyA9IE1hdGgubWF4KFxuICAgIDAsXG4gICAgTWF0aC5taW4oMzIsIE51bWJlci5wYXJzZUludChkZXNpZ24uY2FyZFJhZGl1cyA/PyBcIjE4XCIpIHx8IDApLFxuICApO1xuICBjb25zdCBsb2dvID1cbiAgICBkZXNpZ24uc2hvd0xvZ28gIT09IFwiZmFsc2VcIiAmJiAvXmh0dHBzOlxcL1xcLy9pLnRlc3QoZGVzaWduLmxvZ29VcmwgPz8gXCJcIilcbiAgICAgID8gYDxpbWcgc3JjPVwiJHtcbiAgICAgICAgZXNjYXBlQXV0aEh0bWwoZGVzaWduLmxvZ29VcmwpXG4gICAgICB9XCIgYWx0PVwiXCIgd2lkdGg9XCIke2xvZ29XaWR0aH1cIiBzdHlsZT1cIm1heC13aWR0aDoxMDAlO21heC1oZWlnaHQ6MTAwcHg7aGVpZ2h0OmF1dG87bWFyZ2luOjAgYXV0byAxOHB4XCI+YFxuICAgICAgOiBcIlwiO1xuICBjb25zdCBhcHBOYW1lID0gZGlyZWN0aW9uID09PSBcInJ0bFwiID8gZGVzaWduLmFwcE5hbWVBciA6IGRlc2lnbi5hcHBOYW1lRW47XG4gIGNvbnN0IGZvb3RlciA9IChkaXJlY3Rpb24gPT09IFwicnRsXCIgPyBkZXNpZ24uZm9vdGVyQXIgOiBkZXNpZ24uZm9vdGVyRW4pXG4gICAgLnJlcGxhY2VBbGwoXCJ7e2FwcF9uYW1lfX1cIiwgYXBwTmFtZSk7XG4gIGNvbnN0IGFsaWduID0gZGVzaWduLmxheW91dFN0eWxlID09PSBcInNpbXBsZVwiID8gXCJsZWZ0XCIgOiBcImNlbnRlclwiO1xuICByZXR1cm4gYDwhZG9jdHlwZSBodG1sPjxodG1sIGRpcj1cIiR7ZGlyZWN0aW9ufVwiPjxib2R5IHN0eWxlPVwibWFyZ2luOjA7cGFkZGluZzoyNHB4O2JhY2tncm91bmQ6JHtcbiAgICBzYWZlQ29sb3IoXCJiYWNrZ3JvdW5kQ29sb3JcIiwgXCIjRjNGNkY1XCIpXG4gIH07Zm9udC1mYW1pbHk6QXJpYWwsc2Fucy1zZXJpZjtjb2xvcjoke1xuICAgIHNhZmVDb2xvcihcInRleHRDb2xvclwiLCBcIiMxNzI1MjJcIilcbiAgfVwiPjxkaXYgc3R5bGU9XCJtYXgtd2lkdGg6NTYwcHg7bWFyZ2luOmF1dG87cGFkZGluZzoyOHB4O2JhY2tncm91bmQ6JHtcbiAgICBzYWZlQ29sb3IoXCJzdXJmYWNlQ29sb3JcIiwgXCIjRkZGRkZGXCIpXG4gIH07Ym9yZGVyLXJhZGl1czoke3JhZGl1c31weDt0ZXh0LWFsaWduOiR7YWxpZ259XCI+JHtsb2dvfTxkaXYgc3R5bGU9XCJjb2xvcjoke1xuICAgIHNhZmVDb2xvcihcInByaW1hcnlDb2xvclwiLCBcIiMwNzhBNzVcIilcbiAgfTtmb250LXdlaWdodDpib2xkXCI+JHtcbiAgICBlc2NhcGVBdXRoSHRtbChhcHBOYW1lKVxuICB9PC9kaXY+JHtjb250ZW50fTxwIHN0eWxlPVwibWFyZ2luLXRvcDoyNnB4O2NvbG9yOiM3MzgwN2Q7Zm9udC1zaXplOjEycHhcIj4ke1xuICAgIGVzY2FwZUF1dGhIdG1sKGZvb3RlcilcbiAgfTwvcD48L2Rpdj48L2JvZHk+PC9odG1sPmA7XG59XG5cbmZ1bmN0aW9uIHJlcGxhY2VUZW1wbGF0ZShcbiAgdmFsdWU6IHN0cmluZyxcbiAgdmFyaWFibGVzOiBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+LFxuKTogc3RyaW5nIHtcbiAgcmV0dXJuIHZhbHVlLnJlcGxhY2UoXG4gICAgL1xce1xceyhjdXN0b21lcl9uYW1lfGFwcF9uYW1lfGVtYWlsfG90cClcXH1cXH0vZyxcbiAgICAoXywgbmFtZTogc3RyaW5nKSA9PiB2YXJpYWJsZXNbbmFtZV0gPz8gXCJcIixcbiAgKTtcbn1cblxuLy8vIFN1cGFiYXNlIEF1dGggU2VuZCBFbWFpbCBIb29rLiBJdHMgc2lnbmVkIHJlcXVlc3QgaXMgdmVyaWZpZWQgYmVmb3JlIGFueVxuLy8vIGFkZHJlc3MsIHRva2VuIG9yIHJlZGlyZWN0IGlzIHVzZWQsIHRoZW4gdGhlIHNlcnZlciBzZW5kcyB0aHJvdWdoIEJyZXZvLlxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGhhbmRsZUF1dGhFbWFpbEhvb2soXG4gIHJlcTogUmVxdWVzdCxcbiAgZGVwczoge1xuICAgIGVudjogKG5hbWU6IHN0cmluZykgPT4gc3RyaW5nIHwgdW5kZWZpbmVkO1xuICAgIGZldGNoPzogdHlwZW9mIGZldGNoO1xuICAgIHZlcmlmeT86IChcbiAgICAgIHNlY3JldDogc3RyaW5nLFxuICAgICAgYm9keTogc3RyaW5nLFxuICAgICAgaGVhZGVyczogSGVhZGVycyxcbiAgICApID0+IEF1dGhIb29rUGF5bG9hZDtcbiAgfSxcbik6IFByb21pc2U8UmVzcG9uc2U+IHtcbiAgaWYgKHJlcS5tZXRob2QgIT09IFwiUE9TVFwiKSByZXR1cm4gZmFpbChcIm1ldGhvZF9ub3RfYWxsb3dlZFwiLCA0MDUpO1xuICBjb25zdCBzZWNyZXQgPSBkZXBzLmVudihcIlNFTkRfRU1BSUxfSE9PS19TRUNSRVRcIikgPz8gXCJcIjtcbiAgY29uc3QgYXBpS2V5ID0gZGVwcy5lbnYoXCJCUkVWT19BUElfS0VZXCIpID8/IFwiXCI7XG4gIGNvbnN0IGZyb20gPSBkZXBzLmVudihcIkVNQUlMX0ZST01cIikgPz8gXCJcIjtcbiAgaWYgKCFzZWNyZXQgfHwgIWFwaUtleSB8fCAhZnJvbSkgcmV0dXJuIGZhaWwoXCJlbWFpbF9ub3RfY29uZmlndXJlZFwiLCA1MDMpO1xuXG4gIGxldCBwYXlsb2FkOiBBdXRoSG9va1BheWxvYWQ7XG4gIHRyeSB7XG4gICAgY29uc3QgcmF3ID0gYXdhaXQgcmVxLnRleHQoKTtcbiAgICBjb25zdCB2ZXJpZnkgPSBkZXBzLnZlcmlmeSA/P1xuICAgICAgKChrZXksIGJvZHksIGhlYWRlcnMpID0+XG4gICAgICAgIG5ldyBXZWJob29rKGtleS5yZXBsYWNlKC9edjEsd2hzZWNfLywgXCJcIikpXG4gICAgICAgICAgLnZlcmlmeShib2R5LCBPYmplY3QuZnJvbUVudHJpZXMoaGVhZGVycykpIGFzIEF1dGhIb29rUGF5bG9hZCk7XG4gICAgcGF5bG9hZCA9IHZlcmlmeShzZWNyZXQsIHJhdywgcmVxLmhlYWRlcnMpO1xuICB9IGNhdGNoIHtcbiAgICByZXR1cm4gZmFpbChcInVuYXV0aG9yaXplZFwiLCA0MDEpO1xuICB9XG5cbiAgY29uc3QgYWN0aW9uID0gcGF5bG9hZC5lbWFpbF9kYXRhPy5lbWFpbF9hY3Rpb25fdHlwZSA/PyBcIlwiO1xuICBjb25zdCBmZXRjaGVyID0gZGVwcy5mZXRjaCA/PyBmZXRjaDtcbiAgY29uc3QgZGVzaWduID0gYXdhaXQgcmVhZEVtYWlsRGVzaWduKGRlcHMuZW52LCBmZXRjaGVyKTtcbiAgY29uc3QgbGFuZ3VhZ2UgPSBTdHJpbmcoXG4gICAgcGF5bG9hZC51c2VyPy51c2VyX21ldGFkYXRhPy5bXCJsYW5ndWFnZVwiXSA/P1xuICAgICAgcGF5bG9hZC51c2VyPy51c2VyX21ldGFkYXRhPy5bXCJsb2NhbGVcIl0gPz8gXCJhclwiLFxuICApLnRvTG93ZXJDYXNlKCk7XG4gIGNvbnN0IGFyYWJpYyA9IGxhbmd1YWdlLnN0YXJ0c1dpdGgoXCJhclwiKTtcbiAgbGV0IHRlbXBsYXRlID0gYXV0aEVtYWlsVGVtcGxhdGVzW2FjdGlvbl07XG4gIGlmIChhY3Rpb24gPT09IFwic2lnbnVwXCIpIHtcbiAgICB0ZW1wbGF0ZSA9IHtcbiAgICAgIHN1YmplY3Q6IGFyYWJpYyA/IGRlc2lnbi5zaWdudXBTdWJqZWN0QXIgOiBkZXNpZ24uc2lnbnVwU3ViamVjdEVuLFxuICAgICAgdGl0bGU6IGFyYWJpYyA/IGRlc2lnbi5zaWdudXBUaXRsZUFyIDogZGVzaWduLnNpZ251cFRpdGxlRW4sXG4gICAgICB0ZXh0OiBhcmFiaWMgPyBkZXNpZ24uc2lnbnVwQm9keUFyIDogZGVzaWduLnNpZ251cEJvZHlFbixcbiAgICB9O1xuICB9XG4gIGNvbnN0IGFkZHJlc3MgPSBwYXlsb2FkLnVzZXI/LmVtYWlsPy50cmltKCkgPz8gXCJcIjtcbiAgY29uc3QgdG9rZW4gPSBwYXlsb2FkLmVtYWlsX2RhdGE/LnRva2VuID8/IFwiXCI7XG4gIGNvbnN0IHRva2VuSGFzaCA9IHBheWxvYWQuZW1haWxfZGF0YT8udG9rZW5faGFzaCA/PyBcIlwiO1xuICBpZiAoIXRlbXBsYXRlIHx8ICFhZGRyZXNzIHx8ICF0b2tlbiB8fCAhdG9rZW5IYXNoKSB7XG4gICAgcmV0dXJuIGZhaWwoXCJpbnZhbGlkX2F1dGhfZW1haWxfcGF5bG9hZFwiLCA0MDApO1xuICB9XG4gIGNvbnN0IGN1c3RvbWVyTmFtZSA9IFN0cmluZyhcbiAgICBwYXlsb2FkLnVzZXI/LnVzZXJfbWV0YWRhdGE/LltcImZ1bGxfbmFtZVwiXSA/P1xuICAgICAgcGF5bG9hZC51c2VyPy51c2VyX21ldGFkYXRhPy5bXCJuYW1lXCJdID8/IFwiXCIsXG4gICkuc2xpY2UoMCwgMTYwKTtcbiAgY29uc3QgYXBwTmFtZSA9IGFyYWJpYyA/IGRlc2lnbi5hcHBOYW1lQXIgOiBkZXNpZ24uYXBwTmFtZUVuO1xuICBjb25zdCB2YXJpYWJsZXMgPSB7XG4gICAgY3VzdG9tZXJfbmFtZTogY3VzdG9tZXJOYW1lLFxuICAgIGFwcF9uYW1lOiBhcHBOYW1lLFxuICAgIGVtYWlsOiBhZGRyZXNzLFxuICAgIG90cDogdG9rZW4sXG4gIH07XG4gIHRlbXBsYXRlID0ge1xuICAgIHN1YmplY3Q6IHJlcGxhY2VUZW1wbGF0ZSh0ZW1wbGF0ZS5zdWJqZWN0LCB2YXJpYWJsZXMpLFxuICAgIHRpdGxlOiByZXBsYWNlVGVtcGxhdGUodGVtcGxhdGUudGl0bGUsIHZhcmlhYmxlcyksXG4gICAgdGV4dDogcmVwbGFjZVRlbXBsYXRlKHRlbXBsYXRlLnRleHQsIHZhcmlhYmxlcyksXG4gIH07XG4gIGNvbnN0IG90cExhYmVsID0gYXJhYmljXG4gICAgPyBkZXNpZ24ub3RwTGFiZWxBciA/P1xuICAgICAgXCJcXHV7NjMxfVxcdXs2NDV9XFx1ezYzMn1cXHV7MjB9XFx1ezYyN31cXHV7NjQ0fVxcdXs2MmF9XFx1ezYyZH1cXHV7NjQyfVxcdXs2NDJ9XCJcbiAgICA6IGRlc2lnbi5vdHBMYWJlbEVuID8/IFwiVmVyaWZpY2F0aW9uIGNvZGVcIjtcbiAgY29uc3QgcmVkaXJlY3QgPSBwYXlsb2FkLmVtYWlsX2RhdGE/LnJlZGlyZWN0X3RvIHx8XG4gICAgcGF5bG9hZC5lbWFpbF9kYXRhPy5zaXRlX3VybCB8fCBcIlwiO1xuICBjb25zdCBsaW5rID0gYWN0aW9uICE9PSBcInNpZ251cFwiICYmIHJlZGlyZWN0XG4gICAgPyBgJHtyZWRpcmVjdH0ke3JlZGlyZWN0LmluY2x1ZGVzKFwiP1wiKSA/IFwiJlwiIDogXCI/XCJ9dG9rZW5faGFzaD0ke1xuICAgICAgZW5jb2RlVVJJQ29tcG9uZW50KHRva2VuSGFzaClcbiAgICB9JnR5cGU9JHtlbmNvZGVVUklDb21wb25lbnQoYWN0aW9uKX1gXG4gICAgOiBcIlwiO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBzZW5kRW1haWwoYXBpS2V5LCB7XG4gICAgZnJvbSxcbiAgICB0bzogYWRkcmVzcyxcbiAgICBzdWJqZWN0OiB0ZW1wbGF0ZS5zdWJqZWN0LFxuICAgIHRleHQ6IGAke3RlbXBsYXRlLnRpdGxlfVxcblxcbiR7dGVtcGxhdGUudGV4dH1cXG5cXG4ke3Rva2VufSR7XG4gICAgICBsaW5rID8gYFxcblxcbiR7bGlua31gIDogXCJcIlxuICAgIH1gLFxuICAgIGh0bWw6IGVtYWlsU2hlbGxIdG1sKFxuICAgICAgYDxoMT4ke2VzY2FwZUF1dGhIdG1sKHRlbXBsYXRlLnRpdGxlKX08L2gxPjxwPiR7XG4gICAgICAgIGVzY2FwZUF1dGhIdG1sKHRlbXBsYXRlLnRleHQpXG4gICAgICB9PC9wPiR7XG4gICAgICAgIHRlbXBsYXRlLnRleHQuaW5jbHVkZXModG9rZW4pXG4gICAgICAgICAgPyBcIlwiXG4gICAgICAgICAgOiBgPHAgc3R5bGU9XCJmb250LXNpemU6MTRweFwiPiR7XG4gICAgICAgICAgICBlc2NhcGVBdXRoSHRtbChvdHBMYWJlbClcbiAgICAgICAgICB9PC9wPjxwIHN0eWxlPVwiZm9udC1zaXplOjMycHg7bGV0dGVyLXNwYWNpbmc6OHB4O2ZvbnQtd2VpZ2h0OmJvbGQ7Y29sb3I6JHtcbiAgICAgICAgICAgIC9eI1swLTlhLWZdezZ9JC9pLnRlc3QoZGVzaWduLm90cENvZGVDb2xvciA/PyBcIlwiKVxuICAgICAgICAgICAgICA/IGRlc2lnbi5vdHBDb2RlQ29sb3JcbiAgICAgICAgICAgICAgOiBcIiMwNzhBNzVcIlxuICAgICAgICAgIH1cIj4ke2VzY2FwZUF1dGhIdG1sKHRva2VuKX08L3A+YFxuICAgICAgfSR7bGluayA/IGA8cD48YSBocmVmPVwiJHtlc2NhcGVBdXRoSHRtbChsaW5rKX1cIj5PcGVuIGxpbms8L2E+PC9wPmAgOiBcIlwifWAsXG4gICAgICBkZXNpZ24sXG4gICAgICBhcmFiaWMgPyBcInJ0bFwiIDogXCJsdHJcIixcbiAgICApLFxuICAgIHJlcGx5VG86IGRlcHMuZW52KFwiRU1BSUxfUkVQTFlfVE9cIikgPz8gbnVsbCxcbiAgfSwgZmV0Y2hlcik7XG4gIHJldHVybiByZXN1bHQub2tcbiAgICA/IG5ldyBSZXNwb25zZShcInt9XCIsIHtcbiAgICAgIHN0YXR1czogMjAwLFxuICAgICAgaGVhZGVyczogeyBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIiB9LFxuICAgIH0pXG4gICAgOiBmYWlsKFwiZW1haWxfZGVsaXZlcnlfZmFpbGVkXCIsIDUwMik7XG59XG5cbnR5cGUgSW52aXRhdGlvblJwY1Jlc3VsdCA9IHtcbiAgb2s/OiBib29sZWFuO1xuICByZWFzb24/OiBzdHJpbmc7XG4gIGludml0YXRpb25faWQ/OiBzdHJpbmc7XG4gIHRva2VuPzogc3RyaW5nO1xuICBlbWFpbD86IHN0cmluZztcbiAgZnVsbF9uYW1lPzogc3RyaW5nO1xuICByb2xlX2NvZGU/OiBzdHJpbmc7XG4gIGJyYW5jaF9pZD86IHN0cmluZyB8IG51bGw7XG4gIGV4cGlyZXNfYXQ/OiBzdHJpbmc7XG59O1xuXG5leHBvcnQgdHlwZSBJbnZpdGF0aW9uRW1haWxEZXBzID0ge1xuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZDtcbiAgZmV0Y2g/OiB0eXBlb2YgZmV0Y2g7XG4gIHNlbmQ/OiAoYXBpS2V5OiBzdHJpbmcsIGVtYWlsOiBSZXNlbmRFbWFpbCkgPT4gUHJvbWlzZTxSZXNlbmRSZXN1bHQ+O1xufTtcblxuY29uc3QgaW52aXRhdGlvblJlYXNvbnMgPSBuZXcgU2V0KFtcbiAgXCJpbnZhbGlkX2VtYWlsXCIsXG4gIFwiaW52YWxpZF9uYW1lXCIsXG4gIFwidW5rbm93bl9yb2xlXCIsXG4gIFwib3duZXJfb25seVwiLFxuICBcIm5vdF95b3VyX2JyYW5jaFwiLFxuICBcInVua25vd25fYnJhbmNoXCIsXG4gIFwiYWxyZWFkeV9pbnZpdGVkXCIsXG4gIFwiYWxyZWFkeV9zdGFmZlwiLFxuXSk7XG5jb25zdCBpbnZpdGF0aW9uVG9rZW5QYXR0ZXJuID1cbiAgL15bMC05YS1mXXs4fS1bMC05YS1mXXs0fS1bMC05YS1mXXs0fS1bMC05YS1mXXs0fS1bMC05YS1mXXsxMn0kL2k7XG5cbmFzeW5jIGZ1bmN0aW9uIGJyZXZvRGVsaXZlcnlFdmVudChcbiAgYXBpS2V5OiBzdHJpbmcsXG4gIG1lc3NhZ2VJZDogc3RyaW5nLFxuICBmZXRjaGVyOiB0eXBlb2YgZmV0Y2gsXG4pOiBQcm9taXNlPHsgZXZlbnQ6IHN0cmluZzsgcmVhc29uOiBzdHJpbmcgfCBudWxsIH0gfCBudWxsPiB7XG4gIGNvbnN0IHVybCA9IG5ldyBVUkwoXCJodHRwczovL2FwaS5icmV2by5jb20vdjMvc210cC9zdGF0aXN0aWNzL2V2ZW50c1wiKTtcbiAgdXJsLnNlYXJjaFBhcmFtcy5zZXQoXCJtZXNzYWdlSWRcIiwgbWVzc2FnZUlkKTtcbiAgdXJsLnNlYXJjaFBhcmFtcy5zZXQoXCJkYXlzXCIsIFwiMVwiKTtcbiAgdXJsLnNlYXJjaFBhcmFtcy5zZXQoXCJsaW1pdFwiLCBcIjEwXCIpO1xuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGZldGNoZXIodXJsLCB7IGhlYWRlcnM6IHsgXCJhcGkta2V5XCI6IGFwaUtleSB9IH0pO1xuICBpZiAoIXJlc3BvbnNlLm9rKSByZXR1cm4gbnVsbDtcbiAgY29uc3QgcGF5bG9hZCA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgaWYgKCFBcnJheS5pc0FycmF5KHBheWxvYWQ/LmV2ZW50cykpIHJldHVybiBudWxsO1xuICBjb25zdCBtYXRjaGluZyA9IHBheWxvYWQuZXZlbnRzLmZpbmQoXG4gICAgKGV2ZW50OiBhbnkpID0+XG4gICAgICBldmVudD8ubWVzc2FnZUlkID09PSBtZXNzYWdlSWQgJiYgdHlwZW9mIGV2ZW50Py5ldmVudCA9PT0gXCJzdHJpbmdcIixcbiAgKTtcbiAgaWYgKCFtYXRjaGluZykgcmV0dXJuIG51bGw7XG4gIGNvbnN0IHJlYXNvbiA9IHR5cGVvZiBtYXRjaGluZy5yZWFzb24gPT09IFwic3RyaW5nXCJcbiAgICA/IG1hdGNoaW5nLnJlYXNvblxuICAgICAgLnNwbGl0KC9cXHMrLylcbiAgICAgIC5tYXAoKHBhcnQ6IHN0cmluZykgPT4gcGFydC5pbmNsdWRlcyhcIkBcIikgPyBcIlthZGRyZXNzXVwiIDogcGFydClcbiAgICAgIC5qb2luKFwiIFwiKVxuICAgICAgLnNsaWNlKDAsIDE4MClcbiAgICA6IG51bGw7XG4gIHJldHVybiB7IGV2ZW50OiBtYXRjaGluZy5ldmVudCwgcmVhc29uIH07XG59XG5cbmFzeW5jIGZ1bmN0aW9uIHdhaXRGb3JCcmV2b0RlbGl2ZXJ5RXZlbnQoXG4gIGFwaUtleTogc3RyaW5nLFxuICBtZXNzYWdlSWQ6IHN0cmluZyxcbiAgZmV0Y2hlcjogdHlwZW9mIGZldGNoLFxuKTogUHJvbWlzZTx7IGV2ZW50OiBzdHJpbmc7IHJlYXNvbjogc3RyaW5nIHwgbnVsbCB9IHwgbnVsbD4ge1xuICBmb3IgKGxldCBhdHRlbXB0ID0gMDsgYXR0ZW1wdCA8IDM7IGF0dGVtcHQrKykge1xuICAgIHRyeSB7XG4gICAgICBjb25zdCByZXN1bHQgPSBhd2FpdCBicmV2b0RlbGl2ZXJ5RXZlbnQoYXBpS2V5LCBtZXNzYWdlSWQsIGZldGNoZXIpO1xuICAgICAgaWYgKHJlc3VsdCkgcmV0dXJuIHJlc3VsdDtcbiAgICB9IGNhdGNoIHtcbiAgICAgIC8vIFRoZSBtZXNzYWdlIHNlbmQgaGFzIGFscmVhZHkgc3VjY2VlZGVkOyBkZWxpdmVyeSBkaWFnbm9zdGljcyBhcmUgYmVzdCBlZmZvcnQuXG4gICAgfVxuICAgIGlmIChhdHRlbXB0IDwgMikgYXdhaXQgbmV3IFByb21pc2UoKHJlc29sdmUpID0+IHNldFRpbWVvdXQocmVzb2x2ZSwgMTUwMCkpO1xuICB9XG4gIHJldHVybiBudWxsO1xufVxuXG5mdW5jdGlvbiBpbnZpdGF0aW9uUHVibGlzaGFibGVLZXkoXG4gIGVudjogKG5hbWU6IHN0cmluZykgPT4gc3RyaW5nIHwgdW5kZWZpbmVkLFxuKTogc3RyaW5nIHtcbiAgY29uc3QgZGlyZWN0ID0gZW52KFwiU1VQQUJBU0VfUFVCTElTSEFCTEVfS0VZXCIpID8/IGVudihcIlNVUEFCQVNFX0FOT05fS0VZXCIpO1xuICBpZiAoZGlyZWN0KSByZXR1cm4gZGlyZWN0O1xuICB0cnkge1xuICAgIGNvbnN0IGtleXMgPSBKU09OLnBhcnNlKGVudihcIlNVUEFCQVNFX1BVQkxJU0hBQkxFX0tFWVNcIikgPz8gXCJ7fVwiKTtcbiAgICByZXR1cm4gdHlwZW9mIGtleXMuZGVmYXVsdCA9PT0gXCJzdHJpbmdcIiA/IGtleXMuZGVmYXVsdCA6IFwiXCI7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiBcIlwiO1xuICB9XG59XG5cbmZ1bmN0aW9uIGludml0YXRpb25CYXNlVXJsKHZhbHVlOiBzdHJpbmcgfCB1bmRlZmluZWQpOiBVUkwgfCBudWxsIHtcbiAgaWYgKCF2YWx1ZSkgcmV0dXJuIG51bGw7XG4gIHRyeSB7XG4gICAgY29uc3QgdXJsID0gbmV3IFVSTCh2YWx1ZSk7XG4gICAgaWYgKFxuICAgICAgdXJsLnByb3RvY29sICE9PSBcImh0dHBzOlwiIHx8IHVybC51c2VybmFtZSB8fCB1cmwucGFzc3dvcmQgfHxcbiAgICAgIHVybC5zZWFyY2ggfHwgdXJsLmhhc2ggfHwgdXJsLnNlYXJjaFBhcmFtcy5oYXMoXCJpbnZpdGVcIilcbiAgICApIHJldHVybiBudWxsO1xuICAgIHJldHVybiB1cmw7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiBudWxsO1xuICB9XG59XG5cbmZ1bmN0aW9uIGludml0YXRpb25MaW5rKGJhc2U6IFVSTCwgdG9rZW46IHN0cmluZyk6IHN0cmluZyB7XG4gIGNvbnN0IHVybCA9IG5ldyBVUkwoYmFzZS50b1N0cmluZygpKTtcbiAgdXJsLnNlYXJjaFBhcmFtcy5zZXQoXCJpbnZpdGVcIiwgdG9rZW4pO1xuICByZXR1cm4gdXJsLnRvU3RyaW5nKCk7XG59XG5cbmZ1bmN0aW9uIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShyZWFzb246IHN0cmluZyk6IFJlc3BvbnNlIHtcbiAgcmV0dXJuIGpzb25SZXNwb25zZShcbiAgICB7IG9rOiBmYWxzZSwgcmVhc29uIH0sXG4gICAgcmVhc29uID09PSBcInVuYXV0aG9yaXplZFwiID8gNDAxIDogMjAwLFxuICAgIGludml0YXRpb25Db3JzSGVhZGVycygpLFxuICApO1xufVxuXG4vLy8gQ3JlYXRlcyBhbiBpbnZpdGF0aW9uIHRocm91Z2ggdGhlIGNhbGxlcidzIG93biBwZXJtaXNzaW9uLWNoZWNrZWQgUlBDLCB0aGVuXG4vLy8gc2VuZHMgdGhlIG9uZS10aW1lIGxpbmsgc2VydmVyLXNpZGUuIFRoZSBzZXJ2aWNlIHJvbGUgaXMgbmV2ZXIgcmV0dXJuZWQgdG9cbi8vLyBvciB1c2VkIG9uIGJlaGFsZiBvZiB0aGUgY2FsbGVyIGZvciB0aGUgaW52aXRhdGlvbiBSUEMuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gaGFuZGxlSW52aXRhdGlvblJlcXVlc3QoXG4gIHJlcTogUmVxdWVzdCxcbiAgZGVwczogSW52aXRhdGlvbkVtYWlsRGVwcyA9IHsgZW52OiAobmFtZSkgPT4gRGVuby5lbnYuZ2V0KG5hbWUpIH0sXG4pOiBQcm9taXNlPFJlc3BvbnNlPiB7XG4gIGlmIChyZXEubWV0aG9kID09PSBcIk9QVElPTlNcIikge1xuICAgIHJldHVybiBuZXcgUmVzcG9uc2UoXCJva1wiLCB7IGhlYWRlcnM6IGludml0YXRpb25Db3JzSGVhZGVycygpIH0pO1xuICB9XG4gIGlmIChyZXEubWV0aG9kICE9PSBcIlBPU1RcIikgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcIm1ldGhvZF9ub3RfYWxsb3dlZFwiKTtcblxuICBjb25zdCBlbnYgPSBkZXBzLmVudjtcbiAgY29uc3Qgc3VwYWJhc2VVcmwgPSBlbnYoXCJTVVBBQkFTRV9VUkxcIik/LnJlcGxhY2UoL1xcLyQvLCBcIlwiKSA/PyBcIlwiO1xuICBjb25zdCBhcGlLZXkgPSBpbnZpdGF0aW9uUHVibGlzaGFibGVLZXkoZW52KTtcbiAgY29uc3QgcmVzZW5kS2V5ID0gZW52KFwiUkVTRU5EX0FQSV9LRVlcIikgPz8gXCJcIjtcbiAgY29uc3QgYnJldm9LZXkgPSBlbnYoXCJCUkVWT19BUElfS0VZXCIpID8/IFwiXCI7XG4gIGNvbnN0IGZyb20gPSBlbnYoXCJFTUFJTF9GUk9NXCIpID8/IFwiXCI7XG4gIGlmICghc3VwYWJhc2VVcmwgfHwgIWFwaUtleSB8fCAoIXJlc2VuZEtleSAmJiAhYnJldm9LZXkpIHx8ICFmcm9tKSB7XG4gICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcImVtYWlsX25vdF9jb25maWd1cmVkXCIpO1xuICB9XG5cbiAgY29uc3QgYWNjZXNzVG9rZW4gPSByZXEuaGVhZGVycy5nZXQoXCJBdXRob3JpemF0aW9uXCIpPy5tYXRjaChcbiAgICAvXkJlYXJlclxccysoLispJC9pLFxuICApPy5bMV07XG4gIGlmICghYWNjZXNzVG9rZW4pIHJldHVybiBzYWZlSW52aXRhdGlvbkZhaWx1cmUoXCJ1bmF1dGhvcml6ZWRcIik7XG5cbiAgbGV0IGJvZHk6IGFueTtcbiAgdHJ5IHtcbiAgICBib2R5ID0gYXdhaXQgcmVxLmpzb24oKTtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcImludmFsaWRfcGF5bG9hZFwiKTtcbiAgfVxuICBpZiAoXG4gICAgIWJvZHkgfHwgdHlwZW9mIGJvZHkuZW1haWwgIT09IFwic3RyaW5nXCIgfHxcbiAgICB0eXBlb2YgYm9keS5mdWxsX25hbWUgIT09IFwic3RyaW5nXCIgfHxcbiAgICB0eXBlb2YgYm9keS5yb2xlX2NvZGUgIT09IFwic3RyaW5nXCIgfHxcbiAgICAoYm9keS5icmFuY2hfaWQgIT09IG51bGwgJiYgYm9keS5icmFuY2hfaWQgIT09IHVuZGVmaW5lZCAmJlxuICAgICAgdHlwZW9mIGJvZHkuYnJhbmNoX2lkICE9PSBcInN0cmluZ1wiKVxuICApIHtcbiAgICByZXR1cm4gc2FmZUludml0YXRpb25GYWlsdXJlKFwiaW52YWxpZF9wYXlsb2FkXCIpO1xuICB9XG5cbiAgLy8gS2VlcCB0aGUgZGVwbG95ZWQgYXBwJ3Mgc3VicGF0aCAoR2l0SHViIFBhZ2VzIGhvc3RzIGl0IGJlbG93IC9hZG1pbi8pLlxuICAvLyBBY2NlcHQgYSBjbGllbnQgVVJMIG9ubHkgd2hlbiBpdHMgaG9zdCBtYXRjaGVzIHRoZSBicm93c2VyIE9yaWdpbjsgbmF0aXZlXG4gIC8vIGJ1aWxkcyB1c2UgdGhlIGV4cGxpY2l0IEhUVFBTIEFETUlOX0FQUF9VUkwgc2VjcmV0LlxuICBjb25zdCBvcmlnaW5VcmwgPSBpbnZpdGF0aW9uQmFzZVVybChyZXEuaGVhZGVycy5nZXQoXCJvcmlnaW5cIikgPz8gdW5kZWZpbmVkKTtcbiAgY29uc3QgcmVxdWVzdGVkQXBwVXJsID0gaW52aXRhdGlvbkJhc2VVcmwoYm9keS5hcHBsaWNhdGlvbl91cmwpO1xuICBjb25zdCBzYW1lT3JpZ2luQXBwVXJsID0gcmVxdWVzdGVkQXBwVXJsICYmIG9yaWdpblVybCAmJlxuICAgICAgcmVxdWVzdGVkQXBwVXJsLmhvc3QgPT09IG9yaWdpblVybC5ob3N0XG4gICAgPyByZXF1ZXN0ZWRBcHBVcmxcbiAgICA6IG51bGw7XG4gIGNvbnN0IGFwcFVybCA9IGludml0YXRpb25CYXNlVXJsKGVudihcIkFETUlOX0FQUF9VUkxcIikpID8/XG4gICAgc2FtZU9yaWdpbkFwcFVybCA/P1xuICAgIGludml0YXRpb25CYXNlVXJsKHJlcS5oZWFkZXJzLmdldChcInJlZmVyZXJcIikgPz8gdW5kZWZpbmVkKSA/PyBvcmlnaW5Vcmw7XG4gIGlmICghYXBwVXJsKSByZXR1cm4gc2FmZUludml0YXRpb25GYWlsdXJlKFwiZW1haWxfbm90X2NvbmZpZ3VyZWRcIik7XG5cbiAgY29uc3QgZmV0Y2hlciA9IGRlcHMuZmV0Y2ggPz8gZmV0Y2g7XG4gIHRyeSB7XG4gICAgY29uc3QgYXV0aFJlc3BvbnNlID0gYXdhaXQgZmV0Y2hlcihgJHtzdXBhYmFzZVVybH0vYXV0aC92MS91c2VyYCwge1xuICAgICAgaGVhZGVyczogeyBhcGlrZXk6IGFwaUtleSwgQXV0aG9yaXphdGlvbjogYEJlYXJlciAke2FjY2Vzc1Rva2VufWAgfSxcbiAgICB9KTtcbiAgICBpZiAoIWF1dGhSZXNwb25zZS5vaykgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcInVuYXV0aG9yaXplZFwiKTtcblxuICAgIC8vIFByZXNlcnZlIGNhbGxlciBpZGVudGl0eSBhbmQgUkxTL3Blcm1pc3Npb24gZW5mb3JjZW1lbnQuIE5ldmVyIHN1YnN0aXR1dGVcbiAgICAvLyB0aGUgc2VydmljZSByb2xlIGZvciB0aGlzIFJQQywgZXZlbiB0aG91Z2ggdGhlIG1haWxlciBuZWVkcyBpdCBsYXRlci5cbiAgICBjb25zdCBycGNSZXNwb25zZSA9IGF3YWl0IGZldGNoZXIoXG4gICAgICBgJHtzdXBhYmFzZVVybH0vcmVzdC92MS9ycGMvYWRtaW5faW52aXRlX3N0YWZmYCxcbiAgICAgIHtcbiAgICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgICAgaGVhZGVyczoge1xuICAgICAgICAgIGFwaWtleTogYXBpS2V5LFxuICAgICAgICAgIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHthY2Nlc3NUb2tlbn1gLFxuICAgICAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgcF9lbWFpbDogYm9keS5lbWFpbCxcbiAgICAgICAgICBwX2Z1bGxfbmFtZTogYm9keS5mdWxsX25hbWUsXG4gICAgICAgICAgcF9yb2xlX2NvZGU6IGJvZHkucm9sZV9jb2RlLFxuICAgICAgICAgIHBfYnJhbmNoX2lkOiBib2R5LmJyYW5jaF9pZCA/PyBudWxsLFxuICAgICAgICB9KSxcbiAgICAgIH0sXG4gICAgKTtcbiAgICBpZiAoIXJwY1Jlc3BvbnNlLm9rKSB7XG4gICAgICBpZiAocnBjUmVzcG9uc2Uuc3RhdHVzID09PSA0MDEgfHwgcnBjUmVzcG9uc2Uuc3RhdHVzID09PSA0MDMpIHtcbiAgICAgICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcInBlcm1pc3Npb25fZGVuaWVkXCIpO1xuICAgICAgfVxuICAgICAgLy8gUG9zdGdSRVNUIGNvbW1vbmx5IHJlcG9ydHMgU0VDVVJJVFkgREVGSU5FUiBhdXRob3JpemF0aW9uIGZhaWx1cmVzIGFzXG4gICAgICAvLyBIVFRQIDQwMCB3aXRoIFNRTFNUQVRFIDQyNTAxLiBSZWFkIG9ubHkgdGhlIGNvZGU7IG5ldmVyIGV4cG9zZSBkZXRhaWxzLlxuICAgICAgdHJ5IHtcbiAgICAgICAgY29uc3QgZXJyb3IgPSBhd2FpdCBycGNSZXNwb25zZS5qc29uKCk7XG4gICAgICAgIGlmIChlcnJvcj8uY29kZSA9PT0gXCI0MjUwMVwiKSB7XG4gICAgICAgICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcInBlcm1pc3Npb25fZGVuaWVkXCIpO1xuICAgICAgICB9XG4gICAgICB9IGNhdGNoIHtcbiAgICAgICAgLy8gS2VlcCBhbGwgb3RoZXIgYmFja2VuZCByZXNwb25zZSBib2RpZXMgcHJpdmF0ZS5cbiAgICAgIH1cbiAgICAgIHJldHVybiBzYWZlSW52aXRhdGlvbkZhaWx1cmUoXCJmYWlsZWRcIik7XG4gICAgfVxuXG4gICAgbGV0IGludml0YXRpb24gPSBhd2FpdCBycGNSZXNwb25zZS5qc29uKCkgYXMgSW52aXRhdGlvblJwY1Jlc3VsdDtcbiAgICBpZiAoaW52aXRhdGlvbi5vayAhPT0gdHJ1ZSAmJiBpbnZpdGF0aW9uLnJlYXNvbiA9PT0gXCJhbHJlYWR5X2ludml0ZWRcIikge1xuICAgICAgY29uc3QgcmVzZW5kUmVzcG9uc2UgPSBhd2FpdCBmZXRjaGVyKFxuICAgICAgICBgJHtzdXBhYmFzZVVybH0vcmVzdC92MS9ycGMvYWRtaW5fcmVzZW5kX3N0YWZmX2ludml0YXRpb25gLFxuICAgICAgICB7XG4gICAgICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgICAgICBoZWFkZXJzOiB7XG4gICAgICAgICAgICBhcGlrZXk6IGFwaUtleSxcbiAgICAgICAgICAgIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHthY2Nlc3NUb2tlbn1gLFxuICAgICAgICAgICAgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIsXG4gICAgICAgICAgfSxcbiAgICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IHBfZW1haWw6IGJvZHkuZW1haWwgfSksXG4gICAgICAgIH0sXG4gICAgICApO1xuICAgICAgaWYgKCFyZXNlbmRSZXNwb25zZS5vaykge1xuICAgICAgICBpZiAocmVzZW5kUmVzcG9uc2Uuc3RhdHVzID09PSA0MDEgfHwgcmVzZW5kUmVzcG9uc2Uuc3RhdHVzID09PSA0MDMpIHtcbiAgICAgICAgICByZXR1cm4gc2FmZUludml0YXRpb25GYWlsdXJlKFwicGVybWlzc2lvbl9kZW5pZWRcIik7XG4gICAgICAgIH1cbiAgICAgICAgcmV0dXJuIHNhZmVJbnZpdGF0aW9uRmFpbHVyZShcImZhaWxlZFwiKTtcbiAgICAgIH1cbiAgICAgIGludml0YXRpb24gPSBhd2FpdCByZXNlbmRSZXNwb25zZS5qc29uKCkgYXMgSW52aXRhdGlvblJwY1Jlc3VsdDtcbiAgICB9XG4gICAgaWYgKGludml0YXRpb24ub2sgIT09IHRydWUpIHtcbiAgICAgIGNvbnN0IHJlYXNvbiA9IHR5cGVvZiBpbnZpdGF0aW9uLnJlYXNvbiA9PT0gXCJzdHJpbmdcIiAmJlxuICAgICAgICAgIGludml0YXRpb25SZWFzb25zLmhhcyhpbnZpdGF0aW9uLnJlYXNvbilcbiAgICAgICAgPyBpbnZpdGF0aW9uLnJlYXNvblxuICAgICAgICA6IFwiZmFpbGVkXCI7XG4gICAgICByZXR1cm4ganNvblJlc3BvbnNlKFxuICAgICAgICB7IG9rOiBmYWxzZSwgcmVhc29uLCBpbnZpdGF0aW9uX2lkOiBpbnZpdGF0aW9uLmludml0YXRpb25faWQgPz8gbnVsbCB9LFxuICAgICAgICAyMDAsXG4gICAgICAgIGludml0YXRpb25Db3JzSGVhZGVycygpLFxuICAgICAgKTtcbiAgICB9XG4gICAgaWYgKFxuICAgICAgdHlwZW9mIGludml0YXRpb24udG9rZW4gIT09IFwic3RyaW5nXCIgfHxcbiAgICAgICFpbnZpdGF0aW9uVG9rZW5QYXR0ZXJuLnRlc3QoaW52aXRhdGlvbi50b2tlbikgfHxcbiAgICAgIHR5cGVvZiBpbnZpdGF0aW9uLmVtYWlsICE9PSBcInN0cmluZ1wiIHx8XG4gICAgICB0eXBlb2YgaW52aXRhdGlvbi5mdWxsX25hbWUgIT09IFwic3RyaW5nXCJcbiAgICApIHtcbiAgICAgIHJldHVybiBzYWZlSW52aXRhdGlvbkZhaWx1cmUoXCJmYWlsZWRcIik7XG4gICAgfVxuXG4gICAgY29uc3QgbGluayA9IGludml0YXRpb25MaW5rKGFwcFVybCwgaW52aXRhdGlvbi50b2tlbik7XG4gICAgY29uc3QgZGVzaWduID0gYXdhaXQgcmVhZEVtYWlsRGVzaWduKGVudiwgZmV0Y2hlcik7XG4gICAgY29uc3QgbmFtZSA9IGVzY2FwZUF1dGhIdG1sKGludml0YXRpb24uZnVsbF9uYW1lKTtcbiAgICBjb25zdCBzYWZlTGluayA9IGVzY2FwZUF1dGhIdG1sKGxpbmspO1xuICAgIGNvbnN0IHRpdGxlID0gXCLYr9i52YjYqSDZhNmE2KfZhti22YXYp9mFINil2YTZiSDZgdix2YrZgiDYp9mE2LnZhdmEIHwgU3RhZmYgaW52aXRhdGlvblwiO1xuICAgIGNvbnN0IHRleHQgPVxuICAgICAgYNmF2LHYrdio2YvYpyAke2ludml0YXRpb24uZnVsbF9uYW1lfdiMXFxu2KrZhdiqINiv2LnZiNiq2YMg2YTZhNin2YbYttmF2KfZhSDYpdmE2Ykg2YHYsdmK2YIg2KfZhNi52YXZhC4g2KfZgdiq2K0g2KfZhNix2KfYqNi3INin2YTYqtin2YTZiiDZhNmE2KrYrdmC2YIg2YXZhiDYp9mE2K/YudmI2Kkg2YjYpdmD2YXYp9mEINil2YbYtNin2KEg2K3Ys9in2KjZgzpcXG4ke2xpbmt9XFxuXFxuSGVsbG8gJHtpbnZpdGF0aW9uLmZ1bGxfbmFtZX0sXFxuWW91IGhhdmUgYmVlbiBpbnZpdGVkIHRvIGpvaW4gdGhlIHN0YWZmIHRlYW0uIE9wZW4gdGhpcyBsaW5rIHRvIHZlcmlmeSB0aGUgaW52aXRhdGlvbiBhbmQgZmluaXNoIHNldHRpbmcgdXAgeW91ciBhY2NvdW50OlxcbiR7bGlua31cXG5cXG7Yp9mE2LHYp9io2Lcg2LXYp9mE2K0g2YTZhdix2Kkg2YjYp9it2K/YqSDZiNmE2YXYr9ipINiz2KjYudipINij2YrYp9mFLiBUaGlzIGxpbmsgaXMgc2luZ2xlLXVzZSBhbmQgZXhwaXJlcyBpbiBzZXZlbiBkYXlzLmA7XG4gICAgbGV0IGVtYWlsU2VudCA9IGZhbHNlO1xuICAgIHRyeSB7XG4gICAgICBjb25zdCBlbWFpbDogUmVzZW5kRW1haWwgPSB7XG4gICAgICAgIGZyb20sXG4gICAgICAgIHRvOiBpbnZpdGF0aW9uLmVtYWlsLFxuICAgICAgICBzdWJqZWN0OiB0aXRsZSxcbiAgICAgICAgdGV4dCxcbiAgICAgICAgaHRtbDogZW1haWxTaGVsbEh0bWwoXG4gICAgICAgICAgYDxoMT4ke3RpdGxlfTwvaDE+PHA+2YXYsdit2KjZi9inICR7bmFtZX3YjCDYqtmF2Kog2K/YudmI2KrZgyDZhNmE2KfZhti22YXYp9mFINil2YTZiSDZgdix2YrZgiDYp9mE2LnZhdmELjwvcD48cD5IZWxsbyAke25hbWV9LCB5b3UgaGF2ZSBiZWVuIGludml0ZWQgdG8gam9pbiB0aGUgc3RhZmYgdGVhbS48L3A+PHA+PGEgaHJlZj1cIiR7c2FmZUxpbmt9XCIgc3R5bGU9XCJkaXNwbGF5OmlubGluZS1ibG9jaztwYWRkaW5nOjEycHggMjBweDtiYWNrZ3JvdW5kOiMwNzhBNzU7Y29sb3I6I2ZmZjt0ZXh0LWRlY29yYXRpb246bm9uZTtib3JkZXItcmFkaXVzOjhweFwiPtmB2KrYrSDYp9mE2K/YudmI2KkgLyBPcGVuIGludml0YXRpb248L2E+PC9wPjxwPtin2YTYsdin2KjYtyDYtdin2YTYrSDZhNmF2LHYqSDZiNin2K3Yr9ipINmI2YTZhdiv2Kkg2LPYqNi52Kkg2KPZitin2YUuPGJyPlRoaXMgbGluayBpcyBzaW5nbGUtdXNlIGFuZCBleHBpcmVzIGluIHNldmVuIGRheXMuPC9wPmAsXG4gICAgICAgICAgZGVzaWduLFxuICAgICAgICAgIFwicnRsXCIsXG4gICAgICAgICksXG4gICAgICAgIHJlcGx5VG86IGVudihcIkVNQUlMX1JFUExZX1RPXCIpID8/IG51bGwsXG4gICAgICB9O1xuICAgICAgLy8gU3RhZmYgaW52aXRhdGlvbnMgdXNlIEJyZXZvIHdoZW5ldmVyIGl0cyBrZXkgaXMgY29uZmlndXJlZCwgbWF0Y2hpbmdcbiAgICAgIC8vIHRoZSBwcm92aWRlciB1c2VkIGJ5IHRoZSBhcHAncyBhdXRoZW50aWNhdGlvbiBPVFAgbWVzc2FnZXMuIFJlc2VuZCBpc1xuICAgICAgLy8gb25seSBhIGZhbGxiYWNrIGZvciBkZXBsb3ltZW50cyB3aXRob3V0IGEgQnJldm8ga2V5LlxuICAgICAgbGV0IHByb3ZpZGVyID0gYnJldm9LZXkgPyBcImJyZXZvXCIgOiBcInJlc2VuZFwiO1xuICAgICAgbGV0IHJlc3VsdCA9IGRlcHMuc2VuZFxuICAgICAgICA/IGF3YWl0IGRlcHMuc2VuZChicmV2b0tleSB8fCByZXNlbmRLZXksIGVtYWlsKVxuICAgICAgICA6IGJyZXZvS2V5XG4gICAgICAgID8gYXdhaXQgc2VuZEVtYWlsKGJyZXZvS2V5LCBlbWFpbCwgZmV0Y2hlcilcbiAgICAgICAgOiBhd2FpdCBzZW5kV2l0aFJlc2VuZChyZXNlbmRLZXksIGVtYWlsLCBmZXRjaGVyKTtcbiAgICAgIGlmICghcmVzdWx0Lm9rICYmICFkZXBzLnNlbmQgJiYgYnJldm9LZXkgJiYgcmVzZW5kS2V5KSB7XG4gICAgICAgIHByb3ZpZGVyID0gXCJyZXNlbmRcIjtcbiAgICAgICAgcmVzdWx0ID0gYXdhaXQgc2VuZFdpdGhSZXNlbmQocmVzZW5kS2V5LCBlbWFpbCwgZmV0Y2hlcik7XG4gICAgICB9XG4gICAgICBlbWFpbFNlbnQgPSByZXN1bHQub2s7XG4gICAgICBpZiAoZW1haWxTZW50KSB7XG4gICAgICAgIGNvbnNvbGUubG9nKFwic3RhZmYgaW52aXRhdGlvbiBlbWFpbCBhY2NlcHRlZCBieSBwcm92aWRlclwiLCB7XG4gICAgICAgICAgcHJvdmlkZXIsXG4gICAgICAgICAgbWVzc2FnZUlkOiByZXN1bHQuaWQgPz8gbnVsbCxcbiAgICAgICAgfSk7XG4gICAgICAgIGlmIChwcm92aWRlciA9PT0gXCJicmV2b1wiICYmIHJlc3VsdC5pZCkge1xuICAgICAgICAgIGNvbnN0IGRlbGl2ZXJ5ID0gYXdhaXQgd2FpdEZvckJyZXZvRGVsaXZlcnlFdmVudChcbiAgICAgICAgICAgIGJyZXZvS2V5LFxuICAgICAgICAgICAgcmVzdWx0LmlkLFxuICAgICAgICAgICAgZmV0Y2hlcixcbiAgICAgICAgICApO1xuICAgICAgICAgIGNvbnNvbGUubG9nKFwic3RhZmYgaW52aXRhdGlvbiBkZWxpdmVyeSBldmVudFwiLCB7XG4gICAgICAgICAgICBldmVudDogZGVsaXZlcnk/LmV2ZW50ID8/IFwibm90X3Zpc2libGVfeWV0XCIsXG4gICAgICAgICAgICByZWFzb246IGRlbGl2ZXJ5Py5yZWFzb24gPz8gbnVsbCxcbiAgICAgICAgICB9KTtcbiAgICAgICAgfVxuICAgICAgfSBlbHNlIHtcbiAgICAgICAgY29uc3QgZXJyb3JDbGFzcyA9IHJlc3VsdC5lcnJvcj8ubWF0Y2goL14ocmVzZW5kfGJyZXZvKVxccysoXFxkezN9KS9pKTtcbiAgICAgICAgY29uc29sZS5lcnJvcihcInN0YWZmIGludml0YXRpb24gZW1haWwgZGVsaXZlcnkgZmFpbGVkXCIsIHtcbiAgICAgICAgICBwcm92aWRlcjogZXJyb3JDbGFzcz8uWzFdPy50b0xvd2VyQ2FzZSgpID8/XG4gICAgICAgICAgICAocmVzZW5kS2V5ID8gXCJyZXNlbmRcIiA6IFwiYnJldm9cIiksXG4gICAgICAgICAgc3RhdHVzOiBlcnJvckNsYXNzPy5bMl0gPz8gXCJuZXR3b3JrX29yX3Byb3ZpZGVyX2Vycm9yXCIsXG4gICAgICAgIH0pO1xuICAgICAgfVxuICAgIH0gY2F0Y2gge1xuICAgICAgZW1haWxTZW50ID0gZmFsc2U7XG4gICAgfVxuICAgIHJldHVybiBqc29uUmVzcG9uc2UoXG4gICAgICB7XG4gICAgICAgIG9rOiB0cnVlLFxuICAgICAgICBlbWFpbF9zZW50OiBlbWFpbFNlbnQsXG4gICAgICAgIGFjY2VwdGFuY2VfdXJsOiBsaW5rLFxuICAgICAgICBpbnZpdGF0aW9uOiB7XG4gICAgICAgICAgaW52aXRhdGlvbl9pZDogaW52aXRhdGlvbi5pbnZpdGF0aW9uX2lkLFxuICAgICAgICAgIHRva2VuOiBpbnZpdGF0aW9uLnRva2VuLFxuICAgICAgICAgIGVtYWlsOiBpbnZpdGF0aW9uLmVtYWlsLFxuICAgICAgICAgIGV4cGlyZXNfYXQ6IGludml0YXRpb24uZXhwaXJlc19hdCxcbiAgICAgICAgfSxcbiAgICAgIH0sXG4gICAgICAyMDAsXG4gICAgICBpbnZpdGF0aW9uQ29yc0hlYWRlcnMoKSxcbiAgICApO1xuICB9IGNhdGNoIHtcbiAgICByZXR1cm4gc2FmZUludml0YXRpb25GYWlsdXJlKFwiZmFpbGVkXCIpO1xuICB9XG59XG5cbmV4cG9ydCBmdW5jdGlvbiBpbnZpdGF0aW9uQ29yc0hlYWRlcnMoKTogSGVhZGVyc0luaXQge1xuICByZXR1cm4ge1xuICAgIFwiQWNjZXNzLUNvbnRyb2wtQWxsb3ctT3JpZ2luXCI6IFwiKlwiLFxuICAgIFwiQWNjZXNzLUNvbnRyb2wtQWxsb3ctSGVhZGVyc1wiOlxuICAgICAgXCJhdXRob3JpemF0aW9uLCBhcGlrZXksIGNvbnRlbnQtdHlwZSwgeC1jbGllbnQtaW5mbywgeC1zdXBhYmFzZS1hcGktdmVyc2lvblwiLFxuICAgIFwiQWNjZXNzLUNvbnRyb2wtQWxsb3ctTWV0aG9kc1wiOiBcIlBPU1QsIE9QVElPTlNcIixcbiAgICBcIkFjY2Vzcy1Db250cm9sLU1heC1BZ2VcIjogXCI4NjQwMFwiLFxuICB9O1xufVxuXG4vLy8gVGhlIG5vdGlmaWNhdGlvbiBhcyB0aGUgZGF0YWJhc2UgaGFuZHMgaXQgb3Zlci5cbmV4cG9ydCB0eXBlIEVtYWlsTm90aWZpY2F0aW9uID0ge1xuICBub3RpZmljYXRpb25JZDogc3RyaW5nO1xuICB1c2VySWQ6IHN0cmluZztcbiAgdHlwZTogc3RyaW5nO1xuICB0aXRsZUFyOiBzdHJpbmc7XG4gIHRpdGxlRW46IHN0cmluZztcbiAgYm9keUFyOiBzdHJpbmc7XG4gIGJvZHlFbjogc3RyaW5nO1xuICAvLy8gVGhlIHB1YmxpYyBwaWN0dXJlIG9mIHRoZSBjYW1wYWlnbiwgY2hlY2tlZCBieSBbcHVibGljSW1hZ2VVcmxPZl0uXG4gIGltYWdlVXJsOiBzdHJpbmcgfCBudWxsO1xufTtcblxuLy8vIFRoZSBtYWlsIHN3aXRjaGVzIG9mIG9uZSBjdXN0b21lci5cbi8vL1xuLy8vIFtlbWFpbEVuYWJsZWRdIGlzIHRoZSBtYXN0ZXIgZ2F0ZSBvZiB0aGlzIGNoYW5uZWwgYW5kIGl0IGlzIHNlcGFyYXRlIGZyb21cbi8vLyB0aGUgcHVzaCBnYXRlIG9uIHB1cnBvc2U6IGEgY3VzdG9tZXIgY2FuIHdhbnQgdGhlIG9yZGVyIHJlY2VpcHRzIGluIHRoZVxuLy8vIG1haWxib3ggYW5kIHRoZSBwcm9tb3Mgbm93aGVyZS5cbmV4cG9ydCB0eXBlIEVtYWlsUHJlZmVyZW5jZXMgPSB7XG4gIGVtYWlsRW5hYmxlZDogYm9vbGVhbjtcbiAgb3JkZXJTdGF0dXM6IGJvb2xlYW47XG4gIHByb21vOiBib29sZWFuO1xuICBsb3lhbHR5OiBib29sZWFuO1xuICBzeXN0ZW06IGJvb2xlYW47XG59O1xuXG4vLy8gV2hlcmUgb25lIGN1c3RvbWVyIGlzIHJlYWNoYWJsZSBieSBtYWlsLlxuZXhwb3J0IHR5cGUgRW1haWxDdXN0b21lciA9IHtcbiAgYWRkcmVzczogc3RyaW5nO1xuICBsYW5ndWFnZTogc3RyaW5nIHwgbnVsbDtcbiAgZnVsbE5hbWU/OiBzdHJpbmcgfCBudWxsO1xufTtcblxuLy8vIE9uZSBkZWxpdmVyeSBhdHRlbXB0LCB3cml0dGVuIHRvIGVuZ2FnZW1lbnQuZW1haWxfZGVsaXZlcmllcy5cbmV4cG9ydCB0eXBlIEVtYWlsRGVsaXZlcnlSZWNvcmQgPSB7XG4gIG5vdGlmaWNhdGlvbklkOiBzdHJpbmcgfCBudWxsO1xuICB1c2VySWQ6IHN0cmluZztcbiAgc3RhdHVzOiBcInNlbnRcIiB8IFwiZmFpbGVkXCIgfCBcInNraXBwZWRcIjtcbiAgZXJyb3I6IHN0cmluZyB8IG51bGw7XG59O1xuXG4vLy8gRXZlcnl0aGluZyB0aGUgaGFuZGxlciBuZWVkcyBmcm9tIHRoZSBvdXRzaWRlIHdvcmxkLlxuZXhwb3J0IHR5cGUgRW1haWxEZXBzID0ge1xuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZDtcbiAgZmV0Y2g6IHR5cGVvZiBmZXRjaDtcbiAgc3RvcmU6IEVtYWlsU3RvcmU7XG4gIC8vLyBIYW5kcyBvbmUgbWVzc2FnZSB0byB0aGUgcHJvdmlkZXIuXG4gIHNlbmQ6IChhcGlLZXk6IHN0cmluZywgZW1haWw6IEJyZXZvRW1haWwpID0+IFByb21pc2U8QnJldm9SZXN1bHQ+O1xuICAvLy8gVGhlIEhNQUMgb2YgYW4gdW5zdWJzY3JpYmUgbGluay5cbiAgdW5zdWJzY3JpYmVUb2tlbjogKHVzZXJJZDogc3RyaW5nLCBzZWNyZXQ6IHN0cmluZykgPT4gUHJvbWlzZTxzdHJpbmc+O1xufTtcblxuZXhwb3J0IHR5cGUgTWFya2V0aW5nQ29uc2VudFN0YXR1cyA9IFwiZ3JhbnRlZFwiIHwgXCJyZXZva2VkXCIgfCBcIm1pc3NpbmdcIjtcblxuZXhwb3J0IHR5cGUgTWFya2V0aW5nQ29uc2VudENoZWNrID0ge1xuICBzdGF0dXM6IE1hcmtldGluZ0NvbnNlbnRTdGF0dXM7XG59O1xuXG5leHBvcnQgdHlwZSBWZXJpZmllZEVtYWlsQ2hlY2sgPSB7XG4gIGFkZHJlc3M6IHN0cmluZztcbiAgYXV0aEVtYWlsOiBzdHJpbmcgfCBudWxsO1xuICB2ZXJpZmllZDogYm9vbGVhbjtcbiAgbWF0Y2hlc1Byb2ZpbGU6IGJvb2xlYW47XG59IHwgbnVsbDtcblxuLy8vIFRoZSBkYXRhYmFzZSBzaWRlIG9mIHRoZSBoYW5kbGVyLlxuZXhwb3J0IHR5cGUgRW1haWxTdG9yZSA9IHtcbiAgcmVhZEN1c3RvbWVyOiAodXNlcklkOiBzdHJpbmcpID0+IFByb21pc2U8RW1haWxDdXN0b21lciB8IG51bGw+O1xuICByZWFkUHJlZmVyZW5jZXM6ICh1c2VySWQ6IHN0cmluZykgPT4gUHJvbWlzZTxFbWFpbFByZWZlcmVuY2VzIHwgbnVsbD47XG4gIHJlY29yZERlbGl2ZXJ5OiAoZGVsaXZlcnk6IEVtYWlsRGVsaXZlcnlSZWNvcmQpID0+IFByb21pc2U8dm9pZD47XG4gIC8vLyBUdXJucyB0aGUgbWFpbCBnYXRlIG9mZiwgdGhlIG9uZSB0aGluZyBhbiB1bnN1YnNjcmliZSBsaW5rIGlzIGFsbG93ZWQgdG9cbiAgLy8vIGNoYW5nZSB3aXRob3V0IGEgc2Vzc2lvbi5cbiAgc2V0RW1haWxEaXNhYmxlZDogKHVzZXJJZDogc3RyaW5nKSA9PiBQcm9taXNlPGJvb2xlYW4+O1xuICByZWFkTWFya2V0aW5nQ29uc2VudD86IChcbiAgICB1c2VySWQ6IHN0cmluZyxcbiAgICBjaGFubmVsOiBcImVtYWlsXCIsXG4gICAgcHVycG9zZTogXCJwcm9tb3Rpb25zXCIgfCBcImxveWFsdHlfbWFya2V0aW5nXCIsXG4gICkgPT4gUHJvbWlzZTxNYXJrZXRpbmdDb25zZW50Q2hlY2s+O1xuICByZWFkVmVyaWZpZWRFbWFpbD86ICh1c2VySWQ6IHN0cmluZykgPT4gUHJvbWlzZTxWZXJpZmllZEVtYWlsQ2hlY2s+O1xuICByZWFkTWFya2V0aW5nUmVjaXBpZW50PzogKFxuICAgIG5vdGlmaWNhdGlvbklkOiBzdHJpbmcsXG4gICkgPT4gUHJvbWlzZTx7IGNoYW5uZWw6IHN0cmluZzsgcHVycG9zZTogc3RyaW5nIH0gfCBudWxsPjtcbn07XG5cbmFzeW5jIGZ1bmN0aW9uIG1hcmtldGluZ0NoYW5uZWxTa2lwKFxuICBzdG9yZTogRW1haWxTdG9yZSxcbiAgbm90aWZpY2F0aW9uSWQ6IHN0cmluZyxcbik6IFByb21pc2U8c3RyaW5nIHwgbnVsbD4ge1xuICBpZiAoIXN0b3JlLnJlYWRNYXJrZXRpbmdSZWNpcGllbnQpIHJldHVybiBudWxsO1xuICBjb25zdCByZWNpcGllbnQgPSBhd2FpdCBzdG9yZS5yZWFkTWFya2V0aW5nUmVjaXBpZW50KG5vdGlmaWNhdGlvbklkKTtcbiAgaWYgKCFyZWNpcGllbnQpIHJldHVybiBudWxsO1xuICByZXR1cm4gcmVjaXBpZW50LmNoYW5uZWwgPT09IFwiZW1haWxcIiA/IG51bGwgOiBcImNoYW5uZWxfbm90X3RhcmdldGVkXCI7XG59XG5cbmZ1bmN0aW9uIG1hcmtldGluZ1B1cnBvc2VGb3IoXG4gIHR5cGU6IHN0cmluZyxcbik6IFwicHJvbW90aW9uc1wiIHwgXCJsb3lhbHR5X21hcmtldGluZ1wiIHwgbnVsbCB7XG4gIGlmICh0eXBlID09PSBcInByb21vXCIpIHJldHVybiBcInByb21vdGlvbnNcIjtcbiAgaWYgKHR5cGUgPT09IFwibG95YWx0eVwiKSByZXR1cm4gXCJsb3lhbHR5X21hcmtldGluZ1wiO1xuICByZXR1cm4gbnVsbDtcbn1cblxuYXN5bmMgZnVuY3Rpb24gbWFya2V0aW5nRW1haWxTa2lwUmVhc29uKFxuICBzdG9yZTogRW1haWxTdG9yZSxcbiAgdXNlcklkOiBzdHJpbmcsXG4gIHR5cGU6IHN0cmluZyxcbik6IFByb21pc2U8c3RyaW5nIHwgbnVsbD4ge1xuICBjb25zdCBwdXJwb3NlID0gbWFya2V0aW5nUHVycG9zZUZvcih0eXBlKTtcbiAgaWYgKCFwdXJwb3NlKSByZXR1cm4gbnVsbDtcbiAgaWYgKCFzdG9yZS5yZWFkTWFya2V0aW5nQ29uc2VudCkgcmV0dXJuIFwibWFya2V0aW5nX2NvbnNlbnRfcmVxdWlyZWRcIjtcbiAgY29uc3QgY2hlY2sgPSBhd2FpdCBzdG9yZS5yZWFkTWFya2V0aW5nQ29uc2VudCh1c2VySWQsIFwiZW1haWxcIiwgcHVycG9zZSk7XG4gIGlmIChjaGVjay5zdGF0dXMgIT09IFwiZ3JhbnRlZFwiKSB7XG4gICAgcmV0dXJuIGNoZWNrLnN0YXR1cyA9PT0gXCJyZXZva2VkXCJcbiAgICAgID8gXCJtYXJrZXRpbmdfY29uc2VudF9yZXZva2VkXCJcbiAgICAgIDogXCJtYXJrZXRpbmdfY29uc2VudF9yZXF1aXJlZFwiO1xuICB9XG4gIGNvbnN0IHZlcmlmaWVkID0gc3RvcmUucmVhZFZlcmlmaWVkRW1haWxcbiAgICA/IGF3YWl0IHN0b3JlLnJlYWRWZXJpZmllZEVtYWlsKHVzZXJJZClcbiAgICA6IG51bGw7XG4gIGNvbnN0IHZlcmlmaWVkT2sgPSB2ZXJpZmllZCAhPT0gbnVsbCAmJiB2ZXJpZmllZC52ZXJpZmllZCAmJlxuICAgIHZlcmlmaWVkLm1hdGNoZXNQcm9maWxlO1xuICByZXR1cm4gdmVyaWZpZWRPayA/IG51bGwgOiBcImVtYWlsX25vdF92ZXJpZmllZFwiO1xufVxuXG5leHBvcnQgdHlwZSBFbWFpbFJlc3VsdCA9IHtcbiAgc2VudDogbnVtYmVyO1xuICBmYWlsZWQ6IG51bWJlcjtcbiAgc2tpcHBlZDogYm9vbGVhbjtcbiAgcmVhc29uPzogc3RyaW5nO1xufTtcblxuLy8vIFJlYWRzIHRoZSBub3RpZmljYXRpb24gb3V0IG9mIHRoZSByZXF1ZXN0IGJvZHkuXG5leHBvcnQgZnVuY3Rpb24gcGFyc2VFbWFpbE5vdGlmaWNhdGlvbihcbiAgYm9keTogYW55LFxuICBhbGxvd2VkSW1hZ2VIb3N0OiBzdHJpbmcgfCBudWxsID0gbnVsbCxcbik6IEVtYWlsTm90aWZpY2F0aW9uIHwgbnVsbCB7XG4gIGlmICghYm9keSB8fCB0eXBlb2YgYm9keSAhPT0gXCJvYmplY3RcIikgcmV0dXJuIG51bGw7XG4gIGNvbnN0IG5vdGlmaWNhdGlvbklkID0gYm9keS5ub3RpZmljYXRpb25faWQgPz8gYm9keS5ub3RpZmljYXRpb25JZDtcbiAgY29uc3QgdXNlcklkID0gYm9keS51c2VyX2lkID8/IGJvZHkudXNlcklkO1xuICBpZiAodHlwZW9mIG5vdGlmaWNhdGlvbklkICE9PSBcInN0cmluZ1wiIHx8IHR5cGVvZiB1c2VySWQgIT09IFwic3RyaW5nXCIpIHtcbiAgICByZXR1cm4gbnVsbDtcbiAgfVxuICBjb25zdCBwYXlsb2FkID0gYm9keS5wYXlsb2FkICYmIHR5cGVvZiBib2R5LnBheWxvYWQgPT09IFwib2JqZWN0XCJcbiAgICA/IGJvZHkucGF5bG9hZFxuICAgIDoge307XG4gIHJldHVybiB7XG4gICAgbm90aWZpY2F0aW9uSWQsXG4gICAgdXNlcklkLFxuICAgIHR5cGU6IHR5cGVvZiBib2R5LnR5cGUgPT09IFwic3RyaW5nXCIgPyBib2R5LnR5cGUgOiBcInN5c3RlbVwiLFxuICAgIHRpdGxlQXI6IHR5cGVvZiBib2R5LnRpdGxlX2FyID09PSBcInN0cmluZ1wiID8gYm9keS50aXRsZV9hciA6IFwiXCIsXG4gICAgdGl0bGVFbjogdHlwZW9mIGJvZHkudGl0bGVfZW4gPT09IFwic3RyaW5nXCIgPyBib2R5LnRpdGxlX2VuIDogXCJcIixcbiAgICBib2R5QXI6IHR5cGVvZiBib2R5LmJvZHlfYXIgPT09IFwic3RyaW5nXCIgPyBib2R5LmJvZHlfYXIgOiBcIlwiLFxuICAgIGJvZHlFbjogdHlwZW9mIGJvZHkuYm9keV9lbiA9PT0gXCJzdHJpbmdcIiA/IGJvZHkuYm9keV9lbiA6IFwiXCIsXG4gICAgaW1hZ2VVcmw6IHB1YmxpY0ltYWdlVXJsT2YocGF5bG9hZC5pbWFnZV91cmwsIGFsbG93ZWRJbWFnZUhvc3QpLFxuICB9O1xufVxuXG4vLy8gVGhlIHR5cGUgb2YgdGhlIG5vdGlmaWNhdGlvbiBkZWNpZGVzIHdoaWNoIHN3aXRjaCBhcHBsaWVzLlxuZnVuY3Rpb24gcHJlZmVyZW5jZUtleUZvcih0eXBlOiBzdHJpbmcpOiBrZXlvZiBFbWFpbFByZWZlcmVuY2VzIHwgbnVsbCB7XG4gIHN3aXRjaCAodHlwZSkge1xuICAgIGNhc2UgXCJvcmRlcl9zdGF0dXNcIjpcbiAgICAgIHJldHVybiBcIm9yZGVyU3RhdHVzXCI7XG4gICAgY2FzZSBcInByb21vXCI6XG4gICAgICByZXR1cm4gXCJwcm9tb1wiO1xuICAgIGNhc2UgXCJsb3lhbHR5XCI6XG4gICAgICByZXR1cm4gXCJsb3lhbHR5XCI7XG4gICAgY2FzZSBcInN5c3RlbVwiOlxuICAgICAgcmV0dXJuIFwic3lzdGVtXCI7XG4gICAgZGVmYXVsdDpcbiAgICAgIHJldHVybiBudWxsO1xuICB9XG59XG5cbi8vLyBUcnVlIHdoZW4gdGhlIGN1c3RvbWVyIHJlYWRzIEFyYWJpYy5cbmZ1bmN0aW9uIHdhbnRzQXJhYmljKGxhbmd1YWdlOiBzdHJpbmcgfCBudWxsKTogYm9vbGVhbiB7XG4gIHJldHVybiAobGFuZ3VhZ2UgPz8gXCJcIikudG9Mb3dlckNhc2UoKS5zdGFydHNXaXRoKFwiYXJcIik7XG59XG5cbi8vLyBUaGUgdGV4dCBvZiB0aGUgbGFuZ3VhZ2UgdGhlIGN1c3RvbWVyIHJlYWRzLCB3aXRoIHRoZSBvdGhlciBvbmUgYXMgdGhlXG4vLy8gZmFsbGJhY2sgc28gYSBoYWxmLWZpbGxlZCBjYW1wYWlnbiBzdGlsbCBzZW5kcyBzb21ldGhpbmcgcmVhZGFibGUuXG5mdW5jdGlvbiB0ZXh0T2YoXG4gIGxhbmd1YWdlOiBzdHJpbmcgfCBudWxsLFxuICBhcmFiaWM6IHN0cmluZyxcbiAgZW5nbGlzaDogc3RyaW5nLFxuKTogc3RyaW5nIHtcbiAgY29uc3QgW3ByaW1hcnksIHNlY29uZGFyeV0gPSB3YW50c0FyYWJpYyhsYW5ndWFnZSlcbiAgICA/IFthcmFiaWMsIGVuZ2xpc2hdXG4gICAgOiBbZW5nbGlzaCwgYXJhYmljXTtcbiAgcmV0dXJuIHByaW1hcnkudHJpbSgpIHx8IHNlY29uZGFyeS50cmltKCk7XG59XG5cbi8vLyBUaGUgb25seSBjb3B5IG9mIGEgbm90aWZpY2F0aW9uIGFuIGFkZHJlc3MgZ2V0czogdGhlIGN1c3RvbWVyJ3MgbGFuZ3VhZ2UuXG4vLy8gVGhlIG90aGVyIGxhbmd1YWdlIGlzIG5vdCBhcHBlbmRlZCwgYmVjYXVzZSBhIHJlYWRlciB0aGF0IGRpZCBub3QgYXNrIGZvclxuLy8vIGl0IGlzIG5vaXNlIGluIGEgbWFpbGJveC5cbmV4cG9ydCBmdW5jdGlvbiBlbWFpbENvbnRlbnRPZihcbiAgbm90aWZpY2F0aW9uOiBFbWFpbE5vdGlmaWNhdGlvbixcbiAgbGFuZ3VhZ2U6IHN0cmluZyB8IG51bGwsXG4gIHZhcmlhYmxlczogUmVjb3JkPHN0cmluZywgc3RyaW5nPiA9IHt9LFxuKTogeyBzdWJqZWN0OiBzdHJpbmc7IGJvZHk6IHN0cmluZyB9IHtcbiAgcmV0dXJuIHtcbiAgICBzdWJqZWN0OiByZXBsYWNlVGVtcGxhdGUoXG4gICAgICB0ZXh0T2YobGFuZ3VhZ2UsIG5vdGlmaWNhdGlvbi50aXRsZUFyLCBub3RpZmljYXRpb24udGl0bGVFbiksXG4gICAgICB2YXJpYWJsZXMsXG4gICAgKSxcbiAgICBib2R5OiByZXBsYWNlVGVtcGxhdGUoXG4gICAgICB0ZXh0T2YobGFuZ3VhZ2UsIG5vdGlmaWNhdGlvbi5ib2R5QXIsIG5vdGlmaWNhdGlvbi5ib2R5RW4pLFxuICAgICAgdmFyaWFibGVzLFxuICAgICksXG4gIH07XG59XG5cbi8vLyBUaGUgSFRNTCB0ZXh0IG9mIGEgdmFsdWUsIHNvIGEgdGl0bGUgYW4gYWRtaW4gd3JvdGUgY2Fubm90IG9wZW4gYSB0YWcuXG5mdW5jdGlvbiBlc2NhcGVIdG1sKHZhbHVlOiBzdHJpbmcpOiBzdHJpbmcge1xuICByZXR1cm4gdmFsdWVcbiAgICAucmVwbGFjZSgvJi9nLCBcIiZhbXA7XCIpXG4gICAgLnJlcGxhY2UoLzwvZywgXCImbHQ7XCIpXG4gICAgLnJlcGxhY2UoLz4vZywgXCImZ3Q7XCIpXG4gICAgLnJlcGxhY2UoL1wiL2csIFwiJnF1b3Q7XCIpO1xufVxuXG4vLy8gVGhlIGJvZHkgb2YgdGhlIG1lc3NhZ2UuXG4vLy9cbi8vLyBUaGUgcGljdHVyZSBpcyB0aGUgc2FtZSB2YWxpZGF0ZWQgcHVibGljIFVSTCB0aGUgcHVzaCBzaG93cywgYW5kIGl0IGlzIGxlZnRcbi8vLyBvdXQgZW50aXJlbHkgd2hlbiB0aGUgY2FtcGFpZ24gaGFzIG5vbmUuIEEgbWFpbCBjbGllbnQgY2Fubm90IHJ1biBzY3JpcHRzXG4vLy8gZnJvbSBoZXJlLCBidXQgaXQgY2FuIHN0aWxsIGJlIGZlZCBhIFVSTCBieSBhbiBhZG1pbiwgc28gb25seSB0aGUgc3RvcmFnZVxuLy8vIG9iamVjdHMgb2YgdGhpcyBwcm9qZWN0IHBhc3MuXG5leHBvcnQgZnVuY3Rpb24gZW1haWxIdG1sT2YoXG4gIG5vdGlmaWNhdGlvbjogRW1haWxOb3RpZmljYXRpb24sXG4gIGxhbmd1YWdlOiBzdHJpbmcgfCBudWxsLFxuICB1bnN1YnNjcmliZVVybDogc3RyaW5nLFxuICBkZXNpZ246IEVtYWlsRGVzaWduID0gZGVmYXVsdEVtYWlsRGVzaWduLFxuICBjdXN0b21lck5hbWUgPSBcIlwiLFxuICBhZGRyZXNzID0gXCJcIixcbik6IHN0cmluZyB7XG4gIGNvbnN0IGFwcE5hbWUgPSB3YW50c0FyYWJpYyhsYW5ndWFnZSkgPyBkZXNpZ24uYXBwTmFtZUFyIDogZGVzaWduLmFwcE5hbWVFbjtcbiAgY29uc3QgY29udGVudCA9IGVtYWlsQ29udGVudE9mKG5vdGlmaWNhdGlvbiwgbGFuZ3VhZ2UsIHtcbiAgICBjdXN0b21lcl9uYW1lOiBjdXN0b21lck5hbWUsXG4gICAgYXBwX25hbWU6IGFwcE5hbWUsXG4gICAgZW1haWw6IGFkZHJlc3MsXG4gIH0pO1xuICBjb25zdCBydGwgPSB3YW50c0FyYWJpYyhsYW5ndWFnZSk7XG4gIGNvbnN0IGltYWdlID0gbm90aWZpY2F0aW9uLmltYWdlVXJsXG4gICAgPyBgPHAgc3R5bGU9XCJtYXJnaW46MTZweCAwXCI+PGltZyBzcmM9XCIke1xuICAgICAgZXNjYXBlSHRtbChub3RpZmljYXRpb24uaW1hZ2VVcmwpXG4gICAgfVwiIGFsdD1cIlwiIHdpZHRoPVwiNTYwXCIgc3R5bGU9XCJtYXgtd2lkdGg6MTAwJTtib3JkZXItcmFkaXVzOjEycHg7ZGlzcGxheTpibG9ja1wiPjwvcD5gXG4gICAgOiBcIlwiO1xuICBjb25zdCBoZWFkaW5nID1cbiAgICBgPGgxIHN0eWxlPVwiZm9udC1mYW1pbHk6c3lzdGVtLXVpLHNhbnMtc2VyaWY7Zm9udC1zaXplOjE4cHg7bWFyZ2luOjAgMCA4cHhcIj4ke1xuICAgICAgZXNjYXBlSHRtbChjb250ZW50LnN1YmplY3QpXG4gICAgfTwvaDE+YDtcbiAgY29uc3QgcGFyYWdyYXBoID1cbiAgICBgPHAgc3R5bGU9XCJmb250LWZhbWlseTpzeXN0ZW0tdWksc2Fucy1zZXJpZjtmb250LXNpemU6MTVweDtsaW5lLWhlaWdodDoxLjY7bWFyZ2luOjA7d2hpdGUtc3BhY2U6cHJlLXdyYXBcIj4ke1xuICAgICAgZXNjYXBlSHRtbChjb250ZW50LmJvZHkpXG4gICAgfTwvcD5gO1xuICBjb25zdCBmb290ZXIgPVxuICAgIGA8cCBzdHlsZT1cImZvbnQtZmFtaWx5OnN5c3RlbS11aSxzYW5zLXNlcmlmO2ZvbnQtc2l6ZToxMnB4O2NvbG9yOiM2YjcyODA7bWFyZ2luOjI0cHggMCAwXCI+YCArXG4gICAgKHJ0bFxuICAgICAgPyBgPGEgaHJlZj1cIiR7ZXNjYXBlSHRtbCh1bnN1YnNjcmliZVVybCl9XCI+2KXZitmC2KfZgSDYsdiz2KfYptmEINin2YTYqNix2YrYrzwvYT5gXG4gICAgICA6IGA8YSBocmVmPVwiJHtlc2NhcGVIdG1sKHVuc3Vic2NyaWJlVXJsKX1cIj5TdG9wIHRoZXNlIGUtbWFpbHM8L2E+YCkgK1xuICAgIGA8L3A+YDtcbiAgcmV0dXJuIGVtYWlsU2hlbGxIdG1sKFxuICAgIGhlYWRpbmcgKyBpbWFnZSArIHBhcmFncmFwaCArIGZvb3RlcixcbiAgICBkZXNpZ24sXG4gICAgcnRsID8gXCJydGxcIiA6IFwibHRyXCIsXG4gICk7XG59XG5cbi8vLyBUaGUgaGV4IEhNQUMtU0hBMjU2IG9mIGEgdXNlciBpZC5cbi8vL1xuLy8vIFRoZSB1bnN1YnNjcmliZSBsaW5rIGlzIGNsaWNrZWQgd2l0aG91dCBhIHNlc3Npb24sIHNvIGl0IGhhcyB0byBjYXJyeSBpdHNcbi8vLyBvd24gcHJvb2YgdGhhdCBpdCB3YXMgbWFkZSBieSB0aGlzIHNlcnZlciBmb3IgdGhhdCBjdXN0b21lci4gVGhlIHNlY3JldFxuLy8vIG5ldmVyIGFwcGVhcnMgaW4gdGhlIGxpbms7IG9ubHkgaXRzIGRpZ2VzdCBvdmVyIHRoZSB1c2VyIGlkIGRvZXMsIHdoaWNoIGlzXG4vLy8gdXNlbGVzcyBmb3IgYW55IG90aGVyIGN1c3RvbWVyLlxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIHVuc3Vic2NyaWJlVG9rZW5Gb3IoXG4gIHVzZXJJZDogc3RyaW5nLFxuICBzZWNyZXQ6IHN0cmluZyxcbik6IFByb21pc2U8c3RyaW5nPiB7XG4gIGNvbnN0IGtleSA9IGF3YWl0IGNyeXB0by5zdWJ0bGUuaW1wb3J0S2V5KFxuICAgIFwicmF3XCIsXG4gICAgbmV3IFRleHRFbmNvZGVyKCkuZW5jb2RlKHNlY3JldCksXG4gICAgeyBuYW1lOiBcIkhNQUNcIiwgaGFzaDogXCJTSEEtMjU2XCIgfSxcbiAgICBmYWxzZSxcbiAgICBbXCJzaWduXCJdLFxuICApO1xuICBjb25zdCBzaWduYXR1cmUgPSBhd2FpdCBjcnlwdG8uc3VidGxlLnNpZ24oXG4gICAgXCJITUFDXCIsXG4gICAga2V5LFxuICAgIG5ldyBUZXh0RW5jb2RlcigpLmVuY29kZSh1c2VySWQpLFxuICApO1xuICByZXR1cm4gQXJyYXkuZnJvbShuZXcgVWludDhBcnJheShzaWduYXR1cmUpKVxuICAgIC5tYXAoKGJ5dGUpID0+IGJ5dGUudG9TdHJpbmcoMTYpLnBhZFN0YXJ0KDIsIFwiMFwiKSlcbiAgICAuam9pbihcIlwiKTtcbn1cblxuLy8vIFRoZSBsaW5rIGEgcmVhZGVyIGlzIHNlbnQuIEl0IGlzIHRoZSBhZGRyZXNzIG9mIHRoaXMgZnVuY3Rpb24sIHNvIG9uZVxuLy8vIGRlcGxveW1lbnQgc2VydmVzIGJvdGggdGhlIGRlbGl2ZXJ5IGFuZCB0aGUgdW5zdWJzY3JpYmUuXG5leHBvcnQgZnVuY3Rpb24gdW5zdWJzY3JpYmVVcmxPZihcbiAgcmVxdWVzdFVybDogc3RyaW5nLFxuICB1c2VySWQ6IHN0cmluZyxcbiAgdG9rZW46IHN0cmluZyxcbik6IHN0cmluZyB7XG4gIGNvbnN0IHVybCA9IG5ldyBVUkwocmVxdWVzdFVybCk7XG4gIHVybC5wYXRobmFtZSA9IFwiL2Z1bmN0aW9ucy92MS9zZW5kLWVtYWlsL3Vuc3Vic2NyaWJlXCI7XG4gIHVybC5zZWFyY2ggPSBuZXcgVVJMU2VhcmNoUGFyYW1zKHsgdXNlcl9pZDogdXNlcklkLCB0b2tlbiB9KS50b1N0cmluZygpO1xuICByZXR1cm4gdXJsLnRvU3RyaW5nKCk7XG59XG5cbi8vLyBUcnVlIHdoZW4gdHdvIGRpZ2VzdHMgYXJlIGVxdWFsLCB3aXRob3V0IGxlYWtpbmcgd2hpY2ggYnl0ZSBkaWZmZXJzLlxuZnVuY3Rpb24gdG9rZW5zRXF1YWwoYTogc3RyaW5nLCBiOiBzdHJpbmcpOiBib29sZWFuIHtcbiAgaWYgKGEubGVuZ3RoICE9PSBiLmxlbmd0aCB8fCBhLmxlbmd0aCA9PT0gMCkgcmV0dXJuIGZhbHNlO1xuICBsZXQgZGlmZiA9IDA7XG4gIGZvciAobGV0IGkgPSAwOyBpIDwgYS5sZW5ndGg7IGkrKykgZGlmZiB8PSBhLmNoYXJDb2RlQXQoaSkgXiBiLmNoYXJDb2RlQXQoaSk7XG4gIHJldHVybiBkaWZmID09PSAwO1xufVxuXG4vLy8gVGhlIHdob2xlIGRlbGl2ZXJ5IG9mIG9uZSBub3RpZmljYXRpb24uXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gZGVsaXZlckVtYWlsKFxuICBub3RpZmljYXRpb246IEVtYWlsTm90aWZpY2F0aW9uLFxuICBkZXBzOiBFbWFpbERlcHMsXG4gIHJlcXVlc3RVcmw6IHN0cmluZyxcbik6IFByb21pc2U8RW1haWxSZXN1bHQ+IHtcbiAgY29uc3Qgc3RvcmUgPSBkZXBzLnN0b3JlO1xuICBjb25zdCBjdXN0b21lciA9IGF3YWl0IHN0b3JlLnJlYWRDdXN0b21lcihub3RpZmljYXRpb24udXNlcklkKTtcbiAgY29uc3QgYWRkcmVzcyA9IGN1c3RvbWVyPy5hZGRyZXNzLnRyaW0oKSA/PyBcIlwiO1xuICBjb25zdCBwcmVmZXJlbmNlczogRW1haWxQcmVmZXJlbmNlcyA9XG4gICAgKGF3YWl0IHN0b3JlLnJlYWRQcmVmZXJlbmNlcyhub3RpZmljYXRpb24udXNlcklkKSkgPz8ge1xuICAgICAgZW1haWxFbmFibGVkOiBmYWxzZSxcbiAgICAgIG9yZGVyU3RhdHVzOiB0cnVlLFxuICAgICAgcHJvbW86IHRydWUsXG4gICAgICBsb3lhbHR5OiB0cnVlLFxuICAgICAgc3lzdGVtOiB0cnVlLFxuICAgIH07XG5cbiAgY29uc3QgbWFya2V0aW5nU2tpcCA9XG4gICAgKGF3YWl0IG1hcmtldGluZ0NoYW5uZWxTa2lwKHN0b3JlLCBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQpKSA/P1xuICAgICAgYXdhaXQgbWFya2V0aW5nRW1haWxTa2lwUmVhc29uKFxuICAgICAgICBzdG9yZSxcbiAgICAgICAgbm90aWZpY2F0aW9uLnVzZXJJZCxcbiAgICAgICAgbm90aWZpY2F0aW9uLnR5cGUsXG4gICAgICApO1xuICBpZiAobWFya2V0aW5nU2tpcCkge1xuICAgIGF3YWl0IHN0b3JlLnJlY29yZERlbGl2ZXJ5KHtcbiAgICAgIG5vdGlmaWNhdGlvbklkOiBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQsXG4gICAgICB1c2VySWQ6IG5vdGlmaWNhdGlvbi51c2VySWQsXG4gICAgICBzdGF0dXM6IFwic2tpcHBlZFwiLFxuICAgICAgZXJyb3I6IG1hcmtldGluZ1NraXAsXG4gICAgfSk7XG4gICAgcmV0dXJuIHsgc2VudDogMCwgZmFpbGVkOiAwLCBza2lwcGVkOiB0cnVlLCByZWFzb246IG1hcmtldGluZ1NraXAgfTtcbiAgfVxuXG4gIGNvbnN0IHByZWZlcmVuY2VLZXkgPSBwcmVmZXJlbmNlS2V5Rm9yKG5vdGlmaWNhdGlvbi50eXBlKTtcbiAgY29uc3Qgc2tpcFJlYXNvbiA9ICFhZGRyZXNzXG4gICAgPyBcIm5vX2FkZHJlc3NcIlxuICAgIDogcHJlZmVyZW5jZXMuZW1haWxFbmFibGVkICE9PSB0cnVlXG4gICAgPyBcImVtYWlsX2Rpc2FibGVkXCJcbiAgICA6IHByZWZlcmVuY2VLZXkgIT09IG51bGwgJiYgcHJlZmVyZW5jZXNbcHJlZmVyZW5jZUtleV0gPT09IGZhbHNlXG4gICAgPyBcInR5cGVfZGlzYWJsZWRcIlxuICAgIDogbnVsbDtcblxuICBpZiAoc2tpcFJlYXNvbikge1xuICAgIC8vIEEgc2tpcCBpcyBhIGRlbGl2ZXJ5IHN0YXRlIG9mIGl0cyBvd24sIHNvIHRoZSBhZG1pbiBjYW4gdGVsbCBhIGN1c3RvbWVyXG4gICAgLy8gd2hvIHN3aXRjaGVkIHRoZSBtYWlsIG9mZiBmcm9tIGEgc2VuZCB0aGF0IGJyb2tlLlxuICAgIGF3YWl0IHN0b3JlLnJlY29yZERlbGl2ZXJ5KHtcbiAgICAgIG5vdGlmaWNhdGlvbklkOiBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQsXG4gICAgICB1c2VySWQ6IG5vdGlmaWNhdGlvbi51c2VySWQsXG4gICAgICBzdGF0dXM6IFwic2tpcHBlZFwiLFxuICAgICAgZXJyb3I6IHNraXBSZWFzb24sXG4gICAgfSk7XG4gICAgcmV0dXJuIHsgc2VudDogMCwgZmFpbGVkOiAwLCBza2lwcGVkOiB0cnVlLCByZWFzb246IHNraXBSZWFzb24gfTtcbiAgfVxuXG4gIGNvbnN0IGFwaUtleSA9IGRlcHMuZW52KFwiQlJFVk9fQVBJX0tFWVwiKSA/PyBcIlwiO1xuICBjb25zdCBmcm9tID0gZGVwcy5lbnYoXCJFTUFJTF9GUk9NXCIpID8/IFwiXCI7XG4gIGlmICghYXBpS2V5IHx8ICFmcm9tKSB7XG4gICAgYXdhaXQgc3RvcmUucmVjb3JkRGVsaXZlcnkoe1xuICAgICAgbm90aWZpY2F0aW9uSWQ6IG5vdGlmaWNhdGlvbi5ub3RpZmljYXRpb25JZCxcbiAgICAgIHVzZXJJZDogbm90aWZpY2F0aW9uLnVzZXJJZCxcbiAgICAgIHN0YXR1czogXCJmYWlsZWRcIixcbiAgICAgIGVycm9yOiBcImVtYWlsX25vdF9jb25maWd1cmVkXCIsXG4gICAgfSk7XG4gICAgcmV0dXJuIHtcbiAgICAgIHNlbnQ6IDAsXG4gICAgICBmYWlsZWQ6IDEsXG4gICAgICBza2lwcGVkOiBmYWxzZSxcbiAgICAgIHJlYXNvbjogXCJlbWFpbF9ub3RfY29uZmlndXJlZFwiLFxuICAgIH07XG4gIH1cblxuICBjb25zdCBzZWNyZXQgPSBkZXBzLmVudihcIkVNQUlMX1dFQkhPT0tfU0VDUkVUXCIpID8/IFwiXCI7XG4gIGNvbnN0IGRlc2lnbiA9IGF3YWl0IHJlYWRFbWFpbERlc2lnbihkZXBzLmVudiwgZGVwcy5mZXRjaCk7XG4gIGNvbnN0IHRva2VuID0gYXdhaXQgZGVwcy51bnN1YnNjcmliZVRva2VuKG5vdGlmaWNhdGlvbi51c2VySWQsIHNlY3JldCk7XG4gIGNvbnN0IGFwcE5hbWUgPSB3YW50c0FyYWJpYyhjdXN0b21lciEubGFuZ3VhZ2UpXG4gICAgPyBkZXNpZ24uYXBwTmFtZUFyXG4gICAgOiBkZXNpZ24uYXBwTmFtZUVuO1xuICBjb25zdCB2YXJzID0ge1xuICAgIGN1c3RvbWVyX25hbWU6IGN1c3RvbWVyIS5mdWxsTmFtZSA/PyBcIlwiLFxuICAgIGFwcF9uYW1lOiBhcHBOYW1lLFxuICAgIGVtYWlsOiBhZGRyZXNzLFxuICB9O1xuICBjb25zdCBjb250ZW50ID0gZW1haWxDb250ZW50T2Yobm90aWZpY2F0aW9uLCBjdXN0b21lciEubGFuZ3VhZ2UsIHZhcnMpO1xuICBjb25zdCB1bnN1YnNjcmliZSA9IHVuc3Vic2NyaWJlVXJsT2YoXG4gICAgcmVxdWVzdFVybCxcbiAgICBub3RpZmljYXRpb24udXNlcklkLFxuICAgIHRva2VuLFxuICApO1xuXG4gIGNvbnN0IGVtYWlsOiBCcmV2b0VtYWlsID0ge1xuICAgIGZyb20sXG4gICAgdG86IGFkZHJlc3MsXG4gICAgc3ViamVjdDogY29udGVudC5zdWJqZWN0LFxuICAgIHRleHQ6IGAke2NvbnRlbnQuc3ViamVjdH1cXG5cXG4ke2NvbnRlbnQuYm9keX1cXG5cXG4ke3Vuc3Vic2NyaWJlfWAsXG4gICAgaHRtbDogZW1haWxIdG1sT2YoXG4gICAgICBub3RpZmljYXRpb24sXG4gICAgICBjdXN0b21lciEubGFuZ3VhZ2UsXG4gICAgICB1bnN1YnNjcmliZSxcbiAgICAgIGRlc2lnbixcbiAgICAgIGN1c3RvbWVyIS5mdWxsTmFtZSA/PyBcIlwiLFxuICAgICAgYWRkcmVzcyxcbiAgICApLFxuICAgIHJlcGx5VG86IGRlcHMuZW52KFwiRU1BSUxfUkVQTFlfVE9cIikgPz8gbnVsbCxcbiAgICAvLyBSRkMgODA1ODogYSByZWFkZXIgdGhhdCBwcmVzc2VzIFwidW5zdWJzY3JpYmVcIiBvbmNlIGlzIG9mZiwgd2l0aG91dFxuICAgIC8vIHZpc2l0aW5nIGEgcGFnZSBhbmQgd2l0aG91dCBhIHNlc3Npb24uIFRoZSBsaW5rIGlzIHRoZSBzYW1lIG9uZSB0aGVcbiAgICAvLyBib2R5IHNob3dzLCBzbyB0aGUgdHdvIGNhbiBuZXZlciBkaXNhZ3JlZS5cbiAgICBoZWFkZXJzOiB7XG4gICAgICBcIkxpc3QtVW5zdWJzY3JpYmVcIjogYDwke3Vuc3Vic2NyaWJlfT5gLFxuICAgICAgXCJMaXN0LVVuc3Vic2NyaWJlLVBvc3RcIjogXCJMaXN0LVVuc3Vic2NyaWJlPU9uZS1DbGlja1wiLFxuICAgIH0sXG4gIH07XG5cbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVwcy5zZW5kKGFwaUtleSwgZW1haWwpO1xuICBpZiAocmVzdWx0Lm9rKSB7XG4gICAgYXdhaXQgc3RvcmUucmVjb3JkRGVsaXZlcnkoe1xuICAgICAgbm90aWZpY2F0aW9uSWQ6IG5vdGlmaWNhdGlvbi5ub3RpZmljYXRpb25JZCxcbiAgICAgIHVzZXJJZDogbm90aWZpY2F0aW9uLnVzZXJJZCxcbiAgICAgIHN0YXR1czogXCJzZW50XCIsXG4gICAgICBlcnJvcjogbnVsbCxcbiAgICB9KTtcbiAgICByZXR1cm4geyBzZW50OiAxLCBmYWlsZWQ6IDAsIHNraXBwZWQ6IGZhbHNlIH07XG4gIH1cblxuICBhd2FpdCBzdG9yZS5yZWNvcmREZWxpdmVyeSh7XG4gICAgbm90aWZpY2F0aW9uSWQ6IG5vdGlmaWNhdGlvbi5ub3RpZmljYXRpb25JZCxcbiAgICB1c2VySWQ6IG5vdGlmaWNhdGlvbi51c2VySWQsXG4gICAgc3RhdHVzOiBcImZhaWxlZFwiLFxuICAgIGVycm9yOiByZXN1bHQuZXJyb3IgPz8gXCJ1bmtub3duX2Vycm9yXCIsXG4gIH0pO1xuICByZXR1cm4geyBzZW50OiAwLCBmYWlsZWQ6IDEsIHNraXBwZWQ6IGZhbHNlLCByZWFzb246IHJlc3VsdC5lcnJvciB9O1xufVxuXG4vLy8gVGhlIHVuc3Vic2NyaWJlIHJvdXRlOiBhIGNsaWNrIGZyb20gYSBtYWlsIGNsaWVudCwgd2l0aCBubyBzZXNzaW9uLlxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGhhbmRsZVVuc3Vic2NyaWJlKFxuICByZXE6IFJlcXVlc3QsXG4gIGRlcHM6IFBpY2s8RW1haWxEZXBzLCBcImVudlwiIHwgXCJzdG9yZVwiIHwgXCJ1bnN1YnNjcmliZVRva2VuXCI+LFxuKTogUHJvbWlzZTxSZXNwb25zZT4ge1xuICBjb25zdCB1cmwgPSBuZXcgVVJMKHJlcS51cmwpO1xuICBjb25zdCB1c2VySWQgPSB1cmwuc2VhcmNoUGFyYW1zLmdldChcInVzZXJfaWRcIikgPz8gXCJcIjtcbiAgY29uc3QgdG9rZW4gPSB1cmwuc2VhcmNoUGFyYW1zLmdldChcInRva2VuXCIpID8/IFwiXCI7XG4gIGNvbnN0IHNlY3JldCA9IGRlcHMuZW52KFwiRU1BSUxfV0VCSE9PS19TRUNSRVRcIikgPz8gXCJcIjtcblxuICBjb25zdCB2YWxpZCA9IC9eWzAtOWEtZi1dezM2fSQvaS50ZXN0KHVzZXJJZCkgJiZcbiAgICBzZWNyZXQubGVuZ3RoID4gMCAmJlxuICAgIHRva2Vuc0VxdWFsKHRva2VuLCBhd2FpdCBkZXBzLnVuc3Vic2NyaWJlVG9rZW4odXNlcklkLCBzZWNyZXQpKTtcbiAgaWYgKCF2YWxpZCkge1xuICAgIHJldHVybiBuZXcgUmVzcG9uc2UoXG4gICAgICAnPGh0bWw+PGJvZHkgZGlyPVwicnRsXCI+PHA+2LHYp9io2Lcg2LrZitixINi12KfZhNitPC9wPjwvYm9keT48L2h0bWw+JyxcbiAgICAgIHsgc3RhdHVzOiA0MDAsIGhlYWRlcnM6IHsgXCJDb250ZW50LVR5cGVcIjogXCJ0ZXh0L2h0bWw7IGNoYXJzZXQ9dXRmLThcIiB9IH0sXG4gICAgKTtcbiAgfVxuXG4gIGNvbnN0IGRvbmUgPSBhd2FpdCBkZXBzLnN0b3JlLnNldEVtYWlsRGlzYWJsZWQodXNlcklkKTtcbiAgY29uc3QgYXJhYmljID0gd2FudHNBcmFiaWMoXG4gICAgKGF3YWl0IGRlcHMuc3RvcmUucmVhZEN1c3RvbWVyKHVzZXJJZCkpPy5sYW5ndWFnZSA/PyBudWxsLFxuICApO1xuICBjb25zdCBtZXNzYWdlID0gZG9uZVxuICAgID8gYXJhYmljXG4gICAgICA/IFwi2KrZhSDYpdmK2YLYp9mBINix2LPYp9im2YQg2KfZhNio2LHZitivINmE2YfYsNinINin2YTYrdiz2KfYqC5cIlxuICAgICAgOiBcIkUtbWFpbHMgYXJlIG9mZiBmb3IgdGhpcyBhY2NvdW50LlwiXG4gICAgOiBhcmFiaWNcbiAgICA/IFwi2YTZhSDZitiq2YUg2KfZhNi52KvZiNixINi52YTZiSDYp9mE2K3Ys9in2KguXCJcbiAgICA6IFwiVGhhdCBhY2NvdW50IHdhcyBub3QgZm91bmQuXCI7XG4gIHJldHVybiBuZXcgUmVzcG9uc2UoXG4gICAgYDxodG1sPjxib2R5IGRpcj1cIiR7XG4gICAgICBhcmFiaWMgPyBcInJ0bFwiIDogXCJsdHJcIlxuICAgIH1cIj48cD4ke21lc3NhZ2V9PC9wPjwvYm9keT48L2h0bWw+YCxcbiAgICB7XG4gICAgICBzdGF0dXM6IGRvbmUgPyAyMDAgOiA0MDQsXG4gICAgICBoZWFkZXJzOiB7IFwiQ29udGVudC1UeXBlXCI6IFwidGV4dC9odG1sOyBjaGFyc2V0PXV0Zi04XCIgfSxcbiAgICB9LFxuICApO1xufVxuXG4vLy8gVGhlIFN1cGFiYXNlIHNpZGUgb2YgdGhlIGhhbmRsZXIuXG4vLy9cbi8vLyBUaGUgc2VydmljZSByb2xlIGtleSBieXBhc3NlcyByb3cgbGV2ZWwgc2VjdXJpdHksIHdoaWNoIGlzIHdoYXQgYSBkZWxpdmVyeVxuLy8vIG5lZWRzOiB0aGUgcm93IG9mIHRoZSBjdXN0b21lciBpcyByZWFkIHdpdGhvdXQgdGhlaXIgc2Vzc2lvbiwgYW5kIHRoZSBsb2dcbi8vLyBpcyB3cml0dGVuIHdpdGhvdXQgb25lLiBUaGUgYWRkcmVzcyBjb21lcyBmcm9tIHRoZSBwcm9maWxlIHRoZSBjdXN0b21lclxuLy8vIHNpZ25lZCB1cCB3aXRoLlxuZXhwb3J0IGZ1bmN0aW9uIGNyZWF0ZVN1cGFiYXNlU3RvcmUoXG4gIHVybDogc3RyaW5nLFxuICBzZXJ2aWNlUm9sZUtleTogc3RyaW5nLFxuKTogRW1haWxTdG9yZSB7XG4gIGNvbnN0IGNsaWVudCA9IGNyZWF0ZUNsaWVudCh1cmwsIHNlcnZpY2VSb2xlS2V5LCB7XG4gICAgYXV0aDogeyBwZXJzaXN0U2Vzc2lvbjogZmFsc2UgfSxcbiAgfSk7XG5cbiAgcmV0dXJuIHtcbiAgICBhc3luYyByZWFkQ3VzdG9tZXIodXNlcklkOiBzdHJpbmcpIHtcbiAgICAgIGNvbnN0IHsgZGF0YSwgZXJyb3IgfSA9IGF3YWl0IGNsaWVudFxuICAgICAgICAuZnJvbShcInByb2ZpbGVzXCIpXG4gICAgICAgIC5zZWxlY3QoXCJlbWFpbCwgbGFuZ3VhZ2UsIGZ1bGxfbmFtZVwiKVxuICAgICAgICAuZXEoXCJpZFwiLCB1c2VySWQpXG4gICAgICAgIC5tYXliZVNpbmdsZSgpO1xuICAgICAgaWYgKGVycm9yKSB0aHJvdyBuZXcgRXJyb3IoYHJlYWQgY3VzdG9tZXI6ICR7ZXJyb3IubWVzc2FnZX1gKTtcbiAgICAgIGlmICghZGF0YSkgcmV0dXJuIG51bGw7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBhZGRyZXNzOiAoZGF0YS5lbWFpbCA/PyBcIlwiKS50cmltKCksXG4gICAgICAgIGxhbmd1YWdlOiAoZGF0YS5sYW5ndWFnZSBhcyBzdHJpbmcgfCBudWxsKSA/PyBudWxsLFxuICAgICAgICBmdWxsTmFtZTogKGRhdGEuZnVsbF9uYW1lIGFzIHN0cmluZyB8IG51bGwpID8/IG51bGwsXG4gICAgICB9O1xuICAgIH0sXG5cbiAgICBhc3luYyByZWFkUHJlZmVyZW5jZXModXNlcklkOiBzdHJpbmcpIHtcbiAgICAgIGNvbnN0IHsgZGF0YSwgZXJyb3IgfSA9IGF3YWl0IGNsaWVudFxuICAgICAgICAuZnJvbShcIm5vdGlmaWNhdGlvbl9wcmVmZXJlbmNlc1wiKVxuICAgICAgICAuc2VsZWN0KFwiZW1haWxfZW5hYmxlZCwgb3JkZXJfc3RhdHVzLCBwcm9tbywgbG95YWx0eSwgc3lzdGVtXCIpXG4gICAgICAgIC5lcShcInVzZXJfaWRcIiwgdXNlcklkKVxuICAgICAgICAubWF5YmVTaW5nbGUoKTtcbiAgICAgIGlmIChlcnJvcikgdGhyb3cgbmV3IEVycm9yKGByZWFkIHByZWZlcmVuY2VzOiAke2Vycm9yLm1lc3NhZ2V9YCk7XG4gICAgICBpZiAoIWRhdGEpIHJldHVybiBudWxsO1xuICAgICAgcmV0dXJuIHtcbiAgICAgICAgZW1haWxFbmFibGVkOiBkYXRhLmVtYWlsX2VuYWJsZWQgPT09IHRydWUsXG4gICAgICAgIG9yZGVyU3RhdHVzOiBkYXRhLm9yZGVyX3N0YXR1cyAhPT0gZmFsc2UsXG4gICAgICAgIHByb21vOiBkYXRhLnByb21vICE9PSBmYWxzZSxcbiAgICAgICAgbG95YWx0eTogZGF0YS5sb3lhbHR5ICE9PSBmYWxzZSxcbiAgICAgICAgc3lzdGVtOiBkYXRhLnN5c3RlbSAhPT0gZmFsc2UsXG4gICAgICB9O1xuICAgIH0sXG5cbiAgICBhc3luYyByZWNvcmREZWxpdmVyeShkZWxpdmVyeTogRW1haWxEZWxpdmVyeVJlY29yZCkge1xuICAgICAgY29uc3QgeyBlcnJvciB9ID0gYXdhaXQgY2xpZW50LmZyb20oXCJlbWFpbF9kZWxpdmVyaWVzXCIpLmluc2VydCh7XG4gICAgICAgIG5vdGlmaWNhdGlvbl9pZDogZGVsaXZlcnkubm90aWZpY2F0aW9uSWQsXG4gICAgICAgIHVzZXJfaWQ6IGRlbGl2ZXJ5LnVzZXJJZCxcbiAgICAgICAgc3RhdHVzOiBkZWxpdmVyeS5zdGF0dXMsXG4gICAgICAgIGVycm9yOiBkZWxpdmVyeS5lcnJvcixcbiAgICAgIH0pO1xuICAgICAgaWYgKGVycm9yKSB7XG4gICAgICAgIC8vIFRoZSBsb2cgaXMgYSBkaWFnbm9zdGljLCBuZXZlciBhIHJlYXNvbiB0byBmYWlsIHRoZSBkZWxpdmVyeS5cbiAgICAgICAgY29uc29sZS5lcnJvcihcImVtYWlsIGRlbGl2ZXJ5IGxvZyBmYWlsZWQ6XCIsIGVycm9yLm1lc3NhZ2UpO1xuICAgICAgfVxuICAgIH0sXG5cbiAgICBhc3luYyByZWFkTWFya2V0aW5nUmVjaXBpZW50KG5vdGlmaWNhdGlvbklkKSB7XG4gICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCAoY2xpZW50IGFzIGFueSlcbiAgICAgICAgLnNjaGVtYShcIm1hcmtldGluZ1wiKVxuICAgICAgICAuZnJvbShcImNhbXBhaWduX3JlY2lwaWVudHNcIilcbiAgICAgICAgLnNlbGVjdChcImNoYW5uZWwsIHB1cnBvc2VcIilcbiAgICAgICAgLmVxKFwibm90aWZpY2F0aW9uX2lkXCIsIG5vdGlmaWNhdGlvbklkKVxuICAgICAgICAubWF5YmVTaW5nbGUoKTtcbiAgICAgIGlmIChlcnJvciB8fCAhZGF0YSkgcmV0dXJuIG51bGw7XG4gICAgICByZXR1cm4geyBjaGFubmVsOiBkYXRhLmNoYW5uZWwsIHB1cnBvc2U6IGRhdGEucHVycG9zZSB9O1xuICAgIH0sXG5cbiAgICBhc3luYyByZWFkTWFya2V0aW5nQ29uc2VudCh1c2VySWQsIGNoYW5uZWwsIHB1cnBvc2UpIHtcbiAgICAgIGNvbnN0IHsgZGF0YSwgZXJyb3IgfSA9IGF3YWl0IChjbGllbnQgYXMgYW55KVxuICAgICAgICAuc2NoZW1hKFwibWFya2V0aW5nXCIpXG4gICAgICAgIC5mcm9tKFwiY29uc2VudF9zdGF0ZXNcIilcbiAgICAgICAgLnNlbGVjdChcInN0YXR1c1wiKVxuICAgICAgICAuZXEoXCJ1c2VyX2lkXCIsIHVzZXJJZClcbiAgICAgICAgLmVxKFwiY2hhbm5lbFwiLCBjaGFubmVsKVxuICAgICAgICAuZXEoXCJwdXJwb3NlXCIsIHB1cnBvc2UpXG4gICAgICAgIC5tYXliZVNpbmdsZSgpO1xuICAgICAgaWYgKGVycm9yKSByZXR1cm4geyBzdGF0dXM6IFwibWlzc2luZ1wiIGFzIGNvbnN0IH07XG4gICAgICBpZiAoIWRhdGEpIHJldHVybiB7IHN0YXR1czogXCJtaXNzaW5nXCIgYXMgY29uc3QgfTtcbiAgICAgIHJldHVybiB7IHN0YXR1czogZGF0YS5zdGF0dXMgPT09IFwiZ3JhbnRlZFwiID8gXCJncmFudGVkXCIgOiBcInJldm9rZWRcIiB9O1xuICAgIH0sXG5cbiAgICBhc3luYyByZWFkVmVyaWZpZWRFbWFpbCh1c2VySWQ6IHN0cmluZykge1xuICAgICAgY29uc3QgeyBkYXRhOiBwcm9maWxlRGF0YSwgZXJyb3I6IHByb2ZpbGVFcnJvciB9ID0gYXdhaXQgY2xpZW50XG4gICAgICAgIC5mcm9tKFwicHJvZmlsZXNcIilcbiAgICAgICAgLnNlbGVjdChcImVtYWlsXCIpXG4gICAgICAgIC5lcShcImlkXCIsIHVzZXJJZClcbiAgICAgICAgLm1heWJlU2luZ2xlKCk7XG4gICAgICBpZiAocHJvZmlsZUVycm9yIHx8ICFwcm9maWxlRGF0YSkgcmV0dXJuIG51bGw7XG4gICAgICBjb25zdCBwcm9maWxlRW1haWwgPSAoKHByb2ZpbGVEYXRhIGFzIGFueSkuZW1haWwgPz8gXCJcIikudHJpbSgpO1xuICAgICAgdHJ5IHtcbiAgICAgICAgY29uc3QgeyBkYXRhOiB1c2VyRGF0YSwgZXJyb3I6IHVzZXJFcnJvciB9ID0gYXdhaXQgKGNsaWVudCBhcyBhbnkpLmF1dGhcbiAgICAgICAgICAuYWRtaW4uZ2V0VXNlckJ5SWQodXNlcklkKTtcbiAgICAgICAgaWYgKHVzZXJFcnJvciB8fCAhdXNlckRhdGE/LnVzZXIpIHJldHVybiBudWxsO1xuICAgICAgICBjb25zdCBhdXRoRW1haWwgPSAoKHVzZXJEYXRhLnVzZXIuZW1haWwgPz8gXCJcIikgYXMgc3RyaW5nKS50cmltKCk7XG4gICAgICAgIGNvbnN0IGNvbmZpcm1lZCA9ICh1c2VyRGF0YS51c2VyIGFzIGFueSkuZW1haWxfY29uZmlybWVkX2F0ICE9IG51bGw7XG4gICAgICAgIHJldHVybiB7XG4gICAgICAgICAgYWRkcmVzczogcHJvZmlsZUVtYWlsLFxuICAgICAgICAgIGF1dGhFbWFpbDogYXV0aEVtYWlsIHx8IG51bGwsXG4gICAgICAgICAgdmVyaWZpZWQ6IGNvbmZpcm1lZCxcbiAgICAgICAgICBtYXRjaGVzUHJvZmlsZTpcbiAgICAgICAgICAgIGF1dGhFbWFpbC50b0xvd2VyQ2FzZSgpID09PSBwcm9maWxlRW1haWwudG9Mb3dlckNhc2UoKSAmJlxuICAgICAgICAgICAgcHJvZmlsZUVtYWlsICE9PSBcIlwiLFxuICAgICAgICB9O1xuICAgICAgfSBjYXRjaCB7XG4gICAgICAgIHJldHVybiBudWxsO1xuICAgICAgfVxuICAgIH0sXG5cbiAgICBhc3luYyBzZXRFbWFpbERpc2FibGVkKHVzZXJJZDogc3RyaW5nKSB7XG4gICAgICAvLyBBIGRlZmluZXIgZnVuY3Rpb24sIGJlY2F1c2UgdGhlIHZpZXcgb2YgdGhlIHByZWZlcmVuY2VzIGlzIHJlYWQtb25seVxuICAgICAgLy8gZm9yIGFueXRoaW5nIHRoYXQgaGFzIG5vIHNlc3Npb24uXG4gICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBjbGllbnQucnBjKFwidW5zdWJzY3JpYmVfZW1haWxcIiwge1xuICAgICAgICBwX3VzZXJfaWQ6IHVzZXJJZCxcbiAgICAgIH0pO1xuICAgICAgaWYgKGVycm9yKSB7XG4gICAgICAgIGNvbnNvbGUuZXJyb3IoXCJlbWFpbCB1bnN1YnNjcmliZSBmYWlsZWQ6XCIsIGVycm9yLm1lc3NhZ2UpO1xuICAgICAgICByZXR1cm4gZmFsc2U7XG4gICAgICB9XG4gICAgICByZXR1cm4gZGF0YSA9PT0gdHJ1ZTtcbiAgICB9LFxuICB9O1xufVxuXG5mdW5jdGlvbiBqc29uUmVzcG9uc2UoXG4gIGJvZHk6IHVua25vd24sXG4gIHN0YXR1cyA9IDIwMCxcbiAgaGVhZGVyczogSGVhZGVyc0luaXQgPSB7fSxcbik6IFJlc3BvbnNlIHtcbiAgcmV0dXJuIG5ldyBSZXNwb25zZShKU09OLnN0cmluZ2lmeShib2R5KSwge1xuICAgIHN0YXR1cyxcbiAgICBoZWFkZXJzOiB7XG4gICAgICBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIixcbiAgICAgIC4uLk9iamVjdC5mcm9tRW50cmllcyhuZXcgSGVhZGVycyhoZWFkZXJzKSksXG4gICAgfSxcbiAgfSk7XG59XG5cbmZ1bmN0aW9uIGZhaWwoY29kZTogc3RyaW5nLCBzdGF0dXM6IG51bWJlciwgZGV0YWlsPzogc3RyaW5nKTogUmVzcG9uc2Uge1xuICByZXR1cm4ganNvblJlc3BvbnNlKHsgZXJyb3I6IGNvZGUsIGRldGFpbDogZGV0YWlsID8/IG51bGwgfSwgc3RhdHVzKTtcbn1cblxuLy8vIFRoZSBlbnRyeSBwb2ludCBvZiB0aGUgZnVuY3Rpb24uXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gaGFuZGxlRW1haWxSZXF1ZXN0KFxuICByZXE6IFJlcXVlc3QsXG4gIGRlcHM/OiBQYXJ0aWFsPEVtYWlsRGVwcz4sXG4pOiBQcm9taXNlPFJlc3BvbnNlPiB7XG4gIGlmIChyZXEubWV0aG9kICE9PSBcIlBPU1RcIikge1xuICAgIHJldHVybiBmYWlsKFwibWV0aG9kX25vdF9hbGxvd2VkXCIsIDQwNSk7XG4gIH1cblxuICBjb25zdCBlbnYgPSBkZXBzPy5lbnYgPz8gKChuYW1lOiBzdHJpbmcpID0+IERlbm8uZW52LmdldChuYW1lKSk7XG4gIGNvbnN0IGV4cGVjdGVkID0gZW52KFwiRU1BSUxfV0VCSE9PS19TRUNSRVRcIikgPz8gXCJcIjtcbiAgY29uc3QgcHJvdmlkZWQgPSByZXEuaGVhZGVycy5nZXQoXCJ4LWVtYWlsLXNlY3JldFwiKSA/PyBcIlwiO1xuICBpZiAoIWV4cGVjdGVkIHx8IHByb3ZpZGVkICE9PSBleHBlY3RlZCkge1xuICAgIHJldHVybiBmYWlsKFwidW5hdXRob3JpemVkXCIsIDQwMSk7XG4gIH1cblxuICBsZXQgYm9keTogYW55ID0gbnVsbDtcbiAgdHJ5IHtcbiAgICBib2R5ID0gYXdhaXQgcmVxLmpzb24oKTtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIGZhaWwoXCJpbnZhbGlkX2pzb25cIiwgNDAwKTtcbiAgfVxuXG4gIGNvbnN0IG5vdGlmaWNhdGlvbiA9IHBhcnNlRW1haWxOb3RpZmljYXRpb24oXG4gICAgYm9keSxcbiAgICBzdG9yYWdlSG9zdE9mKGVudihcIlNVUEFCQVNFX1VSTFwiKSksXG4gICk7XG4gIGlmICghbm90aWZpY2F0aW9uKSB7XG4gICAgcmV0dXJuIGZhaWwoXCJpbnZhbGlkX3BheWxvYWRcIiwgNDAwKTtcbiAgfVxuXG4gIGNvbnN0IHN0b3JlID0gZGVwcz8uc3RvcmUgPz9cbiAgICBjcmVhdGVTdXBhYmFzZVN0b3JlKFxuICAgICAgZW52KFwiU1VQQUJBU0VfVVJMXCIpID8/IFwiXCIsXG4gICAgICBlbnYoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpID8/IFwiXCIsXG4gICAgKTtcblxuICBjb25zdCByZXNvbHZlZDogRW1haWxEZXBzID0ge1xuICAgIGVudixcbiAgICBmZXRjaDogZGVwcz8uZmV0Y2ggPz8gZmV0Y2gsXG4gICAgc3RvcmUsXG4gICAgc2VuZDogZGVwcz8uc2VuZCA/P1xuICAgICAgKChhcGlLZXksIGVtYWlsKSA9PiBzZW5kRW1haWwoYXBpS2V5LCBlbWFpbCwgZGVwcz8uZmV0Y2ggPz8gZmV0Y2gpKSxcbiAgICB1bnN1YnNjcmliZVRva2VuOiBkZXBzPy51bnN1YnNjcmliZVRva2VuID8/XG4gICAgICAoKHVzZXJJZCwgc2VjcmV0KSA9PiB1bnN1YnNjcmliZVRva2VuRm9yKHVzZXJJZCwgc2VjcmV0KSksXG4gIH07XG5cbiAgdHJ5IHtcbiAgICBjb25zdCByZXN1bHQgPSBhd2FpdCBkZWxpdmVyRW1haWwobm90aWZpY2F0aW9uLCByZXNvbHZlZCwgcmVxLnVybCk7XG4gICAgY29uc29sZS5sb2coXG4gICAgICBgZW1haWwgJHtub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWR9IC0+IHNlbnQ9JHtyZXN1bHQuc2VudH0gZmFpbGVkPSR7cmVzdWx0LmZhaWxlZH0gc2tpcHBlZD0ke1xuICAgICAgICByZXN1bHQuc2tpcHBlZCA/IDEgOiAwXG4gICAgICB9YCxcbiAgICApO1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UocmVzdWx0KTtcbiAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICBjb25zdCBtZXNzYWdlID0gZXJyb3IgaW5zdGFuY2VvZiBFcnJvciA/IGVycm9yLm1lc3NhZ2UgOiBTdHJpbmcoZXJyb3IpO1xuICAgIGNvbnNvbGUuZXJyb3IoXCJlbWFpbCBkZWxpdmVyeSBmYWlsZWQ6XCIsIG1lc3NhZ2UpO1xuICAgIC8vIFRoZSBub3RpZmljYXRpb24gaXRzZWxmIGlzIGFscmVhZHkgc3RvcmVkLCBzbyBhIGZhaWx1cmUgaGVyZSBpcyBub3QgYW5cbiAgICAvLyBlcnJvciBvZiB0aGUgY2FsbGVyOiB0aGUgZGF0YWJhc2UgbXVzdCBub3QgcmV0cnkgaXQgZm9yZXZlci5cbiAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgc2VudDogMCwgZmFpbGVkOiAwLCBza2lwcGVkOiB0cnVlLCByZWFzb246IG1lc3NhZ2UgfSk7XG4gIH1cbn1cbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSwrQ0FBK0M7QUFDL0MsRUFBRTtBQUNGLHlFQUF5RTtBQUN6RSw2QkFBNkI7QUFDN0IsRUFBRTtBQUNGLHVEQUF1RDtBQUN2RCw2RUFBNkU7QUFDN0UsOEVBQThFO0FBQzlFLDZFQUE2RTtBQUM3RSx1RUFBdUU7QUFDdkUsRUFBRTtBQUNGLCtFQUErRTtBQUMvRSw4RUFBOEU7QUFDOUUsb0JBQW9CO0FBQ3BCLEVBQUU7QUFDRiw4RUFBOEU7QUFDOUUscUVBQXFFO0FBQ3JFLEVBQUU7QUFDRixrREFBa0Q7QUFDbEQsZ0ZBQWdGO0FBQ2hGLHNFQUFzRTtBQUN0RSxnRkFBZ0Y7QUFDaEYsd0RBQXdEO0FBRXhELFNBQVMsWUFBWSxRQUFRLHlDQUF5QztBQUN0RSxTQUdFLFNBQVMsUUFDSixzQkFBc0I7QUFDN0IsU0FHRSxhQUFhLGNBQWMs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
// denoCacheMetadata=17061807127705331029,17648085821176572260