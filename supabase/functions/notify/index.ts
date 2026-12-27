// Push notifications (spec 17): "a new story was shared with you" and, to the
// family owner, "someone joined". Called by two database webhooks (insert on
// story_recipients and family_memberships), which send the header
// x-notify-secret. There is no user session, so config.toml sets
// verify_jwt = false for this function and the secret is the only way in.
//
// Secrets (Supabase function secrets, never in the repo):
//   NOTIFY_WEBHOOK_SECRET   the value of the webhooks' x-notify-secret header
//   FCM_SERVICE_ACCOUNT     the Firebase service-account key (JSON)
// Without both it answers 503 and does nothing.
// Deployed on merge by .github/workflows/supabase.yml.
import { createClient } from "npm:@supabase/supabase-js@2.118.0";
import { FcmClient, parseServiceAccount } from "./fcm.ts";
import { handle, type Store, type Token } from "./logic.ts";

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

function database(): Store {
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, secretKey(), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  // The error's message could quote a row: only its code goes on.
  const check = <T>({ data, error }: { data: T; error: { code?: string } | null }): T => {
    if (error) throw new Error(`database ${error.code ?? ""}`);
    return data;
  };
  return {
    story: async (id) =>
      check(
        await admin.from("stories").select("space_id, created_by, visibility")
          .eq("id", id).maybeSingle(),
      ),
    hasGrant: async (storyId, userId) =>
      check(
        await admin.from("story_recipients").select("story_id")
          .eq("story_id", storyId).eq("grantee_user_id", userId).maybeSingle(),
      ) !== null,
    hidden: async (userId, senderId) =>
      check(
        await admin.from("member_blocks").select("user_id")
          .eq("user_id", userId).eq("blocked_user_id", senderId).maybeSingle(),
      ) !== null,
    member: async (spaceId, userId) =>
      check(
        await admin.from("family_memberships").select("person_id")
          .eq("space_id", spaceId).eq("user_id", userId).maybeSingle(),
      ),
    membership: async (id) =>
      check(
        await admin.from("family_memberships").select("space_id, user_id, role, person_id")
          .eq("id", id).maybeSingle(),
      ),
    owners: async (spaceId) =>
      (check(
        await admin.from("family_memberships").select("user_id")
          .eq("space_id", spaceId).eq("role", "owner"),
      ) ?? []).map((row) => row.user_id as string),
    person: async (id) => {
      const row = check(
        await admin.from("persons").select("full_name, gender").eq("id", id).maybeSingle(),
      );
      return row ? { name: row.full_name, gender: row.gender } : null;
    },
    displayName: async (userId) =>
      check(
        await admin.from("profiles").select("display_name").eq("id", userId).maybeSingle(),
      )?.display_name ?? null,
    tokens: async (userId) =>
      (check(
        await admin.from("push_tokens").select("token, platform, locale, show_names")
          .eq("user_id", userId),
      ) ?? []) as Token[],
    claim: async (kind, subjectId, recipientId) => {
      const { error } = await admin.from("push_sent")
        .insert({ kind, subject_id: subjectId, recipient_id: recipientId });
      // 23505: already there, so already told.
      if (error?.code === "23505") return false;
      check({ data: null, error });
      return true;
    },
    release: async (kind, subjectId, recipientId) => {
      check(
        await admin.from("push_sent").delete()
          .eq("kind", kind).eq("subject_id", subjectId).eq("recipient_id", recipientId),
      );
    },
    deleteToken: async (token, userId) => {
      check(await admin.from("push_tokens").delete().eq("token", token).eq("user_id", userId));
    },
  };
}

const account = parseServiceAccount(Deno.env.get("FCM_SERVICE_ACCOUNT"));
// One client for the life of the instance: it keeps the access token.
const fcm = account ? new FcmClient(account, { fetch }) : null;
const secret = Deno.env.get("NOTIFY_WEBHOOK_SECRET") ?? "";
let store: Store | null = null;

Deno.serve((req) =>
  handle(req, {
    // A short secret would be guessable: treated as not set.
    secret: secret.length >= 32 ? secret : null,
    fcm,
    get store() {
      return store ??= database();
    },
  })
);
