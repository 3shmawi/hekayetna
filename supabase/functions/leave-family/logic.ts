// Leaving a family, apart from the database and the network (both passed
// in), so it can be tested. The user comes from the verified session, never
// from the body; the body only names the family.
import { cleanDeletedFamily, type FileStore } from "../_shared/files.ts";

export interface Deps extends FileStore {
  /** The signed-in user, or null when the token isn't valid. */
  userOf(token: string): Promise<string | null>;
  /** Null when the user isn't in that family. */
  leave(userId: string, spaceId: string): Promise<{ familyDeleted: boolean } | null>;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

export async function handle(req: Request, deps: Deps): Promise<Response> {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "unauthorized" }, 401);
  try {
    const userId = await deps.userOf(token);
    if (!userId) return json({ error: "unauthorized" }, 401);
    const body = await req.json().catch(() => null) as { space_id?: unknown } | null;
    const spaceId = body?.space_id;
    if (typeof spaceId !== "string" || !UUID.test(spaceId)) {
      return json({ error: "bad_request" }, 400);
    }
    const result = await deps.leave(userId, spaceId);
    // Already out (an earlier try whose answer was lost): same result.
    if (!result) return json({ left: true, family_deleted: false }, 200);
    if (result.familyDeleted) await cleanDeletedFamily(deps, spaceId);
    return json({ left: true, family_deleted: result.familyDeleted }, 200);
  } catch {
    console.error("leave-family failed");
    return json({ error: "leave_failed" }, 500);
  }
}
