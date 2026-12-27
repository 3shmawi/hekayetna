// Deletes the calling user's account (Apple and Google require in-app
// account deletion). Rows that reference auth.users with `on delete
// cascade` go with it (stories, photos, grants); the user's files in Storage
// are removed here first.
//
// Called by the app with the user's session (supabase.functions.invoke).
// The platform checks the JWT (verify_jwt, the default); this function
// checks it again with the Auth server and only ever deletes that user.
// Deployed on merge by .github/workflows/supabase.yml.
import { adminClient, fileStore } from "../_shared/admin.ts";
import { cleanDeletedFamily, type FileRow, removeFiles } from "../_shared/files.ts";

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "unauthorized" }, 401);

  const admin = adminClient();

  const { data, error } = await admin.auth.getUser(token);
  if (error || !data.user) return json({ error: "unauthorized" }, 401);

  // The user's own uploads (story audio, photos) first: rows go with the
  // account by cascade, files in Storage don't (migration 0007).
  const { data: files, error: listError } = await admin.rpc(
    "storage_objects_of_user",
    { p_user_id: data.user.id },
  );
  if (listError) {
    console.error("delete-account: listing files failed:", listError.code ?? "");
    return json({ error: "delete_failed" }, 500);
  }
  try {
    await removeFiles(fileStore(admin), (files ?? []) as FileRow[]);
  } catch {
    console.error("delete-account: removing files failed");
    return json({ error: "delete_failed" }, 500);
  }

  // Families nobody else is in are deleted with the account (migration
  // 0017). Their files go after the account, and only if the family is
  // really gone: someone may join in between.
  const { data: families, error: familyError } = await admin.rpc(
    "families_only_of_user",
    { p_user_id: data.user.id },
  );
  if (familyError) {
    console.error("delete-account: listing families failed:", familyError.code ?? "");
    return json({ error: "delete_failed" }, 500);
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(data.user.id);
  if (deleteError) {
    // No user id or email in logs.
    console.error("delete-account failed:", deleteError.status ?? "", deleteError.code ?? "");
    return json({ error: "delete_failed" }, 500);
  }
  for (const { space_id } of (families ?? []) as { space_id: string }[]) {
    await cleanDeletedFamily(fileStore(admin), space_id);
  }
  return json({ deleted: true }, 200);
});
