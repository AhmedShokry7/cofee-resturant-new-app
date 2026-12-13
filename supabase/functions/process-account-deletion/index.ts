import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { handleProcessAccountDeletion } from "./handler.ts";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

Deno.serve((request) =>
  handleProcessAccountDeletion(request, {
    authenticate: async (token) => {
      if (!url || !anonKey) return null;
      const caller = createClient(url, anonKey, {
        auth: { autoRefreshToken: false, persistSession: false },
        global: { headers: { Authorization: `Bearer ${token}` } },
      });
      const { data, error } = await caller.auth.getUser(token);
      return error || !data.user ? null : { id: data.user.id, client: caller };
    },
    claimRequest: async (caller, requestId) => {
      const { data, error } = await caller.rpc(
        "admin_claim_account_deletion_v2",
        { p_id: requestId },
      );
      if (error || !data || typeof data !== "object") return null;
      const claim = data as Record<string, unknown>;
      return typeof claim.user_id === "string" &&
          typeof claim.claim_token === "string"
        ? { subjectId: claim.user_id, claimToken: claim.claim_token }
        : null;
    },
    signOut: async (subjectId) => {
      if (!url || !serviceKey) throw new Error("service unavailable");
      const admin = createClient(url, serviceKey, {
        auth: { autoRefreshToken: false, persistSession: false },
      });
      const { error } = await admin.auth.admin.signOut(subjectId, "global");
      if (error) throw error;
    },
    deleteUser: async (subjectId) => {
      if (!url || !serviceKey) throw new Error("service unavailable");
      const admin = createClient(url, serviceKey, {
        auth: { autoRefreshToken: false, persistSession: false },
      });
      const { error } = await admin.auth.admin.deleteUser(subjectId);
      if (!error) return;
      // Deletion may have succeeded even if the response was lost. Confirm
      // absence before treating an already-removed identity as a retryable
      // failure; this lets the leased finish RPC anonymize the retained profile.
      const { data, error: lookupError } = await admin.auth.admin.getUserById(
        subjectId,
      );
      if (data.user) throw error;
      if (lookupError && lookupError.code !== "user_not_found") {
        throw lookupError;
      }
    },
    finishRequest: async (requestId, subjectId, claimToken, errorMessage) => {
      if (!url || !serviceKey) throw new Error("service unavailable");
      const admin = createClient(url, serviceKey, {
        auth: { autoRefreshToken: false, persistSession: false },
      });
      const { error } = await admin.rpc("service_finish_account_deletion_v2", {
        p_id: requestId,
        p_user: subjectId,
        p_claim_token: claimToken,
        p_error: errorMessage,
      });
      if (error) throw error;
    },
  })
);
