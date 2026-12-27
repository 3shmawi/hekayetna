// The service-role client and the Storage calls shared by the account
// functions. Server only: the key never leaves the function.
import { createClient } from "npm:@supabase/supabase-js@2.118.0";
import type { FileRow, FileStore } from "./files.ts";

/** The project's secret key: the new `sb_secret_…` key, or the legacy service role key. */
function secretKey(): string {
  const keys = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (keys) {
    const parsed = JSON.parse(keys) as Record<string, string>;
    if (parsed.default) return parsed.default;
  }
  const legacy = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!legacy) throw new Error("no secret key available");
  return legacy;
}

export const adminClient = () =>
  createClient(Deno.env.get("SUPABASE_URL")!, secretKey(), {
    auth: { persistSession: false, autoRefreshToken: false },
  });

export function fileStore(admin: ReturnType<typeof adminClient>): FileStore {
  return {
    filesOfDeletedFamily: async (spaceId) => {
      const { data, error } = await admin.rpc("storage_objects_of_deleted_family", {
        p_space_id: spaceId,
      });
      // The error's message could quote a row: only its code goes on.
      if (error) throw new Error(`database ${error.code ?? ""}`);
      return (data ?? []) as FileRow[];
    },
    remove: async (bucket, names) => {
      const { error } = await admin.storage.from(bucket).remove(names);
      if (error) throw new Error("storage");
    },
  };
}
