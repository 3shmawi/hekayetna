// What `notify` does, apart from the database and the network (both passed
// in), so it can be tested. The webhook's body is untrusted: only ids are
// taken from it, and every row is read again with the service role.
//
// Nothing here logs a token, an id, a name or a body.

import type { FcmClient, SendResult } from "./fcm.ts";
import { type Kind, type Locale, messageText, type Sender } from "./text.ts";

export interface Token {
  token: string;
  platform: string;
  locale: Locale;
  show_names: boolean;
}

export interface Store {
  story(id: string): Promise<{ space_id: string; created_by: string; visibility: string } | null>;
  hasGrant(storyId: string, userId: string): Promise<boolean>;
  /** The recipient chose "hide this member" for the sender. */
  hidden(userId: string, senderId: string): Promise<boolean>;
  member(spaceId: string, userId: string): Promise<{ person_id: string | null } | null>;
  membership(id: string): Promise<
    { space_id: string; user_id: string; role: string; person_id: string | null } | null
  >;
  owners(spaceId: string): Promise<string[]>;
  person(id: string): Promise<Sender | null>;
  displayName(userId: string): Promise<string | null>;
  tokens(userId: string): Promise<Token[]>;
  /** False when this message was already claimed. */
  claim(kind: Kind, subjectId: string, recipientId: string): Promise<boolean>;
  release(kind: Kind, subjectId: string, recipientId: string): Promise<void>;
  deleteToken(token: string, userId: string): Promise<void>;
}

export interface Deps {
  /** Null while the function's secrets are not set. */
  secret: string | null;
  fcm: FcmClient | null;
  store: Store;
}

const MAX_BODY = 16_000;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

async function sha256(value: string): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value)));
}

/** Compares digests, so the time taken says nothing about the secret. */
async function sameSecret(given: string, wanted: string): Promise<boolean> {
  const [a, b] = await Promise.all([sha256(given), sha256(wanted)]);
  let difference = 0;
  for (let i = 0; i < a.length; i++) difference |= a[i] ^ b[i];
  return difference === 0;
}

/** A grouping key that says nothing about what it stands for. */
async function tag(prefix: string, id: string): Promise<string> {
  const digest = await sha256(`${prefix}:${id}`);
  return prefix + Array.from(digest.slice(0, 12), (b) => b.toString(16).padStart(2, "0")).join("");
}

interface Notice {
  kind: Kind;
  /** The story or the membership: with the recipient, one message ever. */
  subjectId: string;
  recipientId: string;
  spaceId: string;
  storyId?: string;
  sender: () => Promise<Sender | null>;
}

async function senderOf(store: Store, userId: string, personId: string | null): Promise<Sender> {
  const person = personId ? await store.person(personId) : null;
  return person?.name ? person : { name: await store.displayName(userId), gender: null };
}

async function newStory(
  store: Store,
  record: Record<string, unknown>,
): Promise<Notice[]> {
  const { story_id: storyId, grantee_user_id: recipientId } = record;
  if (typeof storyId !== "string" || !UUID.test(storyId)) return [];
  if (typeof recipientId !== "string" || !UUID.test(recipientId)) return [];
  const story = await store.story(storyId);
  // A grant row can outlive a story made private again: visibility counts too.
  if (!story || !["selected", "family"].includes(story.visibility)) return [];
  if (story.created_by === recipientId) return [];
  if (!(await store.hasGrant(storyId, recipientId))) return [];
  if (!(await store.member(story.space_id, recipientId))) return [];
  if (await store.hidden(recipientId, story.created_by)) return [];
  return [{
    kind: "new_story",
    subjectId: storyId,
    recipientId,
    spaceId: story.space_id,
    storyId,
    sender: async () => {
      const creator = await store.member(story.space_id, story.created_by);
      return senderOf(store, story.created_by, creator?.person_id ?? null);
    },
  }];
}

async function memberJoined(
  store: Store,
  record: Record<string, unknown>,
): Promise<Notice[]> {
  const { id } = record;
  if (typeof id !== "string" || !UUID.test(id)) return [];
  const joined = await store.membership(id);
  // The owner creating their own family tells nobody.
  if (!joined || joined.role === "owner") return [];
  const owners = await store.owners(joined.space_id);
  return owners.filter((owner) => owner !== joined.user_id).map((owner) => ({
    kind: "member_joined" as const,
    subjectId: id,
    recipientId: owner,
    spaceId: joined.space_id,
    sender: () => senderOf(store, joined.user_id, joined.person_id),
  }));
}

/** False when nothing went out and trying again could help. */
async function deliver(store: Store, fcm: FcmClient, notice: Notice): Promise<boolean> {
  const tokens = await store.tokens(notice.recipientId);
  if (tokens.length === 0) return true;
  const { kind, subjectId, recipientId } = notice;
  // Claimed before sending, so two calls can't both send.
  if (!(await store.claim(kind, subjectId, recipientId))) return true;
  let results: SendResult[] = [];
  try {
    const sender = tokens.some((t) => t.show_names) ? await notice.sender() : null;
    const family = await tag("f", notice.spaceId);
    const collapse = await tag(kind === "new_story" ? "s" : "m", subjectId);
    results = await Promise.all(tokens.map(async (t) => {
      const result = await fcm.send({
        token: t.token,
        notification: { body: messageText(kind, t.locale, t.show_names ? sender : null) },
        data: notice.storyId ? { type: kind, story_id: notice.storyId } : { type: kind },
        android: {
          collapse_key: collapse,
          priority: "HIGH",
          notification: { channel_id: "family", tag: collapse },
        },
        apns: {
          headers: { "apns-collapse-id": collapse },
          payload: { aps: { "thread-id": family, "content-available": 1 } },
        },
      });
      // A failed clean-up must not undo what was sent; the next send retries.
      if (result === "unregistered") {
        await store.deleteToken(t.token, recipientId).catch(() => {});
      }
      return result;
    }));
  } catch (error) {
    await store.release(kind, subjectId, recipientId);
    throw error;
  }
  // Wrong credentials or a disabled API: not retried, so say it happened.
  if (results.includes("failed")) console.error("notify: a send was refused");
  if (!results.includes("sent") && results.includes("retryable")) {
    await store.release(kind, subjectId, recipientId);
    return false;
  }
  return true;
}

export async function handle(request: Request, deps: Deps): Promise<Response> {
  if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const { secret, fcm } = deps;
  if (!secret || !fcm) return json({ error: "not_configured" }, 503);
  if (!(await sameSecret(request.headers.get("x-notify-secret") ?? "", secret))) {
    return json({ error: "unauthorized" }, 401);
  }
  const body = await request.text();
  if (body.length > MAX_BODY) return json({ error: "too_large" }, 413);
  let payload: Record<string, unknown>;
  try {
    payload = JSON.parse(body);
  } catch {
    return json({ error: "bad_request" }, 400);
  }
  const record = payload?.record;
  if (typeof record !== "object" || record === null) return json({ error: "bad_request" }, 400);
  if (payload.type !== "INSERT" || payload.schema !== "public") return json({ ignored: true }, 200);

  try {
    const { store } = deps;
    const row = record as Record<string, unknown>;
    const notices = payload.table === "story_recipients"
      ? await newStory(store, row)
      : payload.table === "family_memberships"
      ? await memberJoined(store, row)
      : [];
    let ok = true;
    for (const notice of notices) ok = (await deliver(store, fcm, notice)) && ok;
    return ok ? json({ done: true }, 200) : json({ error: "send_failed" }, 503);
  } catch {
    console.error("notify failed");
    return json({ error: "notify_failed" }, 500);
  }
}
