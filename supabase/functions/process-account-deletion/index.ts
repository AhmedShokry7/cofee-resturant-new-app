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
        "admin_claim_account_deletion",
        { p_id: requestId },
      );
      return error || typeof data !== "string" ? null : data;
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
      if (error) throw error;
    },
    finishRequest: async (requestId, subjectId, errorMessage) => {
      if (!url || !serviceKey) throw new Error("service unavailable");
      const admin = createClient(url, serviceKey, {
        auth: { autoRefreshToken: false, persistSession: false },
      });
      const { error } = await admin.rpc("service_finish_account_deletion", {
        p_id: requestId,
        p_user: subjectId,
        p_error: errorMessage,
      });
      if (error) throw error;
    },
  })
);
