// delete-account edge function (JWT required; see supabase/config.toml).
import { createClient } from "npm:@supabase/supabase-js@2";
import { log } from "../_shared/log.ts";
import { serviceClient } from "../_shared/supabase.ts";
import { handle } from "./handler.ts";

const db = serviceClient();
const BUCKET = "payment-proofs";
const PAGE = 1000;

Deno.serve((req) =>
  handle(req, {
    log,
    async accountFor(jwt) {
      const anon = createClient(
        Deno.env.get("SUPABASE_URL")!,
        Deno.env.get("SUPABASE_ANON_KEY")!,
        { auth: { persistSession: false } },
      );
      const { data, error } = await anon.auth.getUser(jwt);
      const user = data.user;
      if (error || !user) return null;
      return {
        userId: user.id,
        lastSignInAt: user.last_sign_in_at
          ? new Date(user.last_sign_in_at)
          : null,
      };
    },
    async ownedBusinesses(userId) {
      const { data, error } = await db
        .from("business_members")
        .select("business_id")
        .eq("user_id", userId)
        .eq("role", "owner");
      if (error) throw new Error("membership lookup failed");
      return data.map((m) => m.business_id as string);
    },
    async purgeStorage(businessId) {
      // Always re-list from the start: removed files drop out of the list.
      for (;;) {
        const { data, error } = await db.storage
          .from(BUCKET)
          .list(businessId, { limit: PAGE });
        if (error) throw new Error("storage list failed");
        if (data.length === 0) return;
        const { error: rmError } = await db.storage
          .from(BUCKET)
          .remove(data.map((f) => `${businessId}/${f.name}`));
        if (rmError) throw new Error("storage remove failed");
      }
    },
    async deleteBusiness(businessId) {
      const { error } = await db.from("businesses").delete().eq(
        "id",
        businessId,
      );
      if (error) throw new Error("business delete failed");
    },
    async deleteUser(userId) {
      const { error } = await db.auth.admin.deleteUser(userId);
      // Already gone counts as done (idempotent).
      if (error && error.status !== 404) throw new Error("user delete failed");
    },
  })
);
