// Takes the calling user out of a family. When they were its last member the
// family is deleted (migration 0017) and its files are removed here, because
// SQL can't delete files in Storage.
//
// Called by the app with the user's session (supabase.functions.invoke). The
// platform checks the JWT (verify_jwt, the default); the user is read again
// from the Auth server. Deployed on merge by .github/workflows/supabase.yml.
import { adminClient, fileStore } from "../_shared/admin.ts";
import { handle } from "./logic.ts";

Deno.serve((req) => {
  const admin = adminClient();
  return handle(req, {
    ...fileStore(admin),
    userOf: async (token) => {
      const { data, error } = await admin.auth.getUser(token);
      return error ? null : data.user?.id ?? null;
    },
    leave: async (userId, spaceId) => {
      const { data, error } = await admin.rpc("leave_family_as", {
        p_user_id: userId,
        p_space_id: spaceId,
      });
      if (error?.code === "P0002") return null;
      if (error) throw new Error(`database ${error.code ?? ""}`);
      return { familyDeleted: data === true };
    },
  });
});
