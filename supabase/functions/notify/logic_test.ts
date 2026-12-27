// deno test --no-remote supabase/functions/notify/
// No network and no permissions: a fake fetch, a fake database and a key made
// while the test runs (never one in the repository).
import assert from "node:assert/strict";
import { FcmClient, parseServiceAccount, type ServiceAccount } from "./fcm.ts";
import { type Deps, handle, type Store, type Token } from "./logic.ts";
import { cleanName, messageText } from "./text.ts";

const STORY = "11111111-1111-1111-1111-111111111111";
const SPACE = "22222222-2222-2222-2222-222222222222";
const SITTO = "33333333-3333-3333-3333-333333333333";
const ME = "44444444-4444-4444-4444-444444444444";
const MEMBERSHIP = "55555555-5555-5555-5555-555555555555";
const SECRET = "s".repeat(40);

let cached: Promise<{ account: ServiceAccount; publicKey: CryptoKey }> | null = null;
function testAccount() {
  return cached ??= (async () => {
    const pair = await crypto.subtle.generateKey(
      {
        name: "RSASSA-PKCS1-v1_5",
        modulusLength: 2048,
        publicExponent: new Uint8Array([1, 0, 1]),
        hash: "SHA-256",
      },
      true,
      ["sign", "verify"],
    );
    const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
    const label = ["PRIVATE", "KEY"].join(" ");
    const pem = `-----BEGIN ${label}-----\n${
      btoa(String.fromCharCode(...der))
    }\n-----END ${label}-----\n`;
    return {
      account: {
        projectId: "family-test",
        clientEmail: "notify@family-test.example",
        privateKey: pem,
      },
      publicKey: pair.publicKey,
    };
  })();
}

interface Sent {
  token: string;
  notification: { body: string };
  data: Record<string, string>;
  android: { collapse_key: string; notification: { tag: string } };
  apns: { headers: Record<string, string>; payload: { aps: Record<string, unknown> } };
}

class FakeGoogle {
  sent: Sent[] = [];
  oauth = 0;
  assertions: string[] = [];
  oauthStatus = 200;
  /** Answers per token, used in order; the last one repeats. */
  answers: Record<string, number[]> = {};
  unregistered = new Set<string>();

  fetch = (async (input: string | URL | Request, init?: RequestInit) => {
    const url = String(input);
    if (url === "https://oauth2.googleapis.com/token") {
      this.oauth++;
      this.assertions.push((init!.body as URLSearchParams).get("assertion")!);
      return new Response(JSON.stringify({ access_token: `access-${this.oauth}`, expires_in: 3600 }), {
        status: this.oauthStatus,
      });
    }
    assert.equal(url, "https://fcm.googleapis.com/v1/projects/family-test/messages:send");
    const message = JSON.parse(init!.body as string).message as Sent;
    if (this.unregistered.has(message.token)) {
      return new Response(
        JSON.stringify({ error: { details: [{ errorCode: "UNREGISTERED" }] } }),
        { status: 404 },
      );
    }
    const queue = this.answers[message.token] ?? [200];
    const status = queue.length > 1 ? queue.shift()! : queue[0];
    if (status === 200) this.sent.push(message);
    return await Promise.resolve(new Response("{}", { status }));
  }) as typeof fetch;
}

class FakeStore implements Store {
  visibility = "family";
  grant = true;
  members = new Map<string, string | null>([[ME, null], [SITTO, "p-sitto"]]);
  role = "member";
  ownerIds = [SITTO];
  myTokens: Token[] = [
    { token: "phone-a", platform: "ios", locale: "en", show_names: true },
    { token: "phone-b", platform: "android", locale: "ar", show_names: false },
  ];
  claimed = new Set<string>();
  deleted: string[] = [];
  nameReads = 0;

  story(id: string) {
    return Promise.resolve(
      id === STORY ? { space_id: SPACE, created_by: SITTO, visibility: this.visibility } : null,
    );
  }
  hasGrant() {
    return Promise.resolve(this.grant);
  }
  hiddenPairs = new Set<string>();
  hidden(userId: string, senderId: string) {
    return Promise.resolve(this.hiddenPairs.has(`${userId}:${senderId}`));
  }
  member(_: string, userId: string) {
    return Promise.resolve(
      this.members.has(userId) ? { person_id: this.members.get(userId)! } : null,
    );
  }
  membership(id: string) {
    return Promise.resolve(
      id === MEMBERSHIP ? { space_id: SPACE, user_id: ME, role: this.role, person_id: null } : null,
    );
  }
  owners() {
    return Promise.resolve(this.ownerIds);
  }
  person() {
    this.nameReads++;
    return Promise.resolve({ name: "Sitto Fatma", gender: "female" });
  }
  displayName() {
    this.nameReads++;
    return Promise.resolve("Nour");
  }
  tokens() {
    return Promise.resolve(this.myTokens);
  }
  claim(kind: string, subject: string, recipient: string) {
    const key = `${kind}/${subject}/${recipient}`;
    if (this.claimed.has(key)) return Promise.resolve(false);
    this.claimed.add(key);
    return Promise.resolve(true);
  }
  release(kind: string, subject: string, recipient: string) {
    this.claimed.delete(`${kind}/${subject}/${recipient}`);
    return Promise.resolve();
  }
  deleteToken(token: string) {
    this.deleted.push(token);
    return Promise.resolve();
  }
}

async function setup() {
  const { account } = await testAccount();
  const google = new FakeGoogle();
  const store = new FakeStore();
  const waits: number[] = [];
  const fcm = new FcmClient(account, {
    fetch: google.fetch,
    sleep: (ms) => Promise.resolve(void waits.push(ms)),
  });
  const deps: Deps = { secret: SECRET, fcm, store };
  return { google, store, waits, deps };
}

const newStoryBody = {
  type: "INSERT",
  schema: "public",
  table: "story_recipients",
  record: { story_id: STORY, grantee_user_id: ME },
};
const joinedBody = {
  type: "INSERT",
  schema: "public",
  table: "family_memberships",
  record: { id: MEMBERSHIP, user_id: "ignored", role: "ignored" },
};

const post = (body: unknown, secret: string | null = SECRET) =>
  new Request("https://example.test/notify", {
    method: "POST",
    headers: secret === null ? {} : { "x-notify-secret": secret },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });

Deno.test("text per locale and names setting", () => {
  const sitto = { name: "Sitto Fatma", gender: "female" };
  assert.equal(messageText("new_story", "en", sitto), "Sitto Fatma shared a story with you");
  assert.equal(
    messageText("new_story", "ar", { name: "ستو فاطمة", gender: "female" }),
    "ستو فاطمة شاركتك حكاية",
  );
  assert.equal(
    messageText("new_story", "ar", { name: "جدو", gender: "male" }),
    "جدو شاركك حكاية",
  );
  assert.equal(messageText("new_story", "ar", { name: "نور", gender: null }), "حكاية جديدة من نور");
  assert.equal(messageText("new_story", "en", null), "A new family story was shared with you");
  assert.equal(messageText("member_joined", "en", { name: "Nour", gender: null }), "Nour joined the family");
  assert.equal(messageText("member_joined", "en", { name: "  ", gender: null }), "Someone new joined your family");
  assert.equal(messageText("member_joined", "ar", null), "حد جديد انضم لعيلتك");
});

Deno.test("names are cleaned and cut", () => {
  assert.equal(cleanName("  a\n\u202eb\u0000 "), "a b");
  assert.equal(cleanName("x".repeat(200))!.length, 60);
  assert.equal(cleanName("\u200f"), null);
});

Deno.test("a shared story reaches each phone once, ids only", async () => {
  const { google, store, deps } = await setup();

  assert.equal((await handle(post(newStoryBody), deps)).status, 200);
  assert.equal((await handle(post(newStoryBody), deps)).status, 200);

  assert.deepEqual(google.sent.map((m) => m.token).sort(), ["phone-a", "phone-b"]);
  const [en, ar] = [...google.sent].sort((a, b) => a.token.localeCompare(b.token));
  assert.equal(en.notification.body, "Sitto Fatma shared a story with you");
  assert.equal(ar.notification.body, "حكاية عيلة جديدة اتشاركت معاك");
  assert.deepEqual(en.data, { type: "new_story", story_id: STORY });
  assert.equal(en.android.collapse_key, ar.android.collapse_key);
  assert.equal(en.apns.headers["apns-collapse-id"], en.android.collapse_key);
  const grouping = JSON.stringify([en.android, en.apns]);
  assert.ok(!grouping.includes(STORY) && !grouping.includes(SPACE));
  assert.equal(google.oauth, 1, "the access token is kept");
  assert.equal(store.claimed.size, 1);
});

Deno.test("a recipient who hid the sender isn't told", async () => {
  const { google, store, deps } = await setup();
  store.hiddenPairs.add(`${newStoryBody.record.grantee_user_id}:${SITTO}`);

  assert.equal((await handle(post(newStoryBody), deps)).status, 200);

  assert.equal(google.sent.length, 0);
});

Deno.test("no name is read when no phone shows names", async () => {
  const { store, deps } = await setup();
  store.myTokens = [{ token: "p", platform: "ios", locale: "en", show_names: false }];

  await handle(post(newStoryBody), deps);

  assert.equal(store.nameReads, 0);
});

Deno.test("the assertion is signed for the messaging scope only", async () => {
  const { google, deps } = await setup();
  const { publicKey } = await testAccount();

  await handle(post(newStoryBody), deps);

  const [header, claims, signature] = google.assertions[0].split(".");
  const bytes = (part: string) =>
    Uint8Array.from(atob(part.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
  assert.ok(
    await crypto.subtle.verify(
      "RSASSA-PKCS1-v1_5",
      publicKey,
      bytes(signature),
      new TextEncoder().encode(`${header}.${claims}`),
    ),
  );
  const read = JSON.parse(new TextDecoder().decode(bytes(claims)));
  assert.equal(read.scope, "https://www.googleapis.com/auth/firebase.messaging");
  assert.equal(read.aud, "https://oauth2.googleapis.com/token");
  assert.equal(read.exp - read.iat, 3600);
});

for (
  const [name, change] of [
    ["the grant is gone", (s: FakeStore) => void (s.grant = false)],
    ["the story is private again", (s: FakeStore) => void (s.visibility = "private")],
    ["the member left the family", (s: FakeStore) => void s.members.delete(ME)],
  ] as const
) {
  Deno.test(`nothing is sent when ${name}`, async () => {
    const { google, store, deps } = await setup();
    change(store);

    assert.equal((await handle(post(newStoryBody), deps)).status, 200);
    assert.equal(google.sent.length, 0);
    assert.equal(store.claimed.size, 0);
  });
}

Deno.test("the creator is never told about their own story", async () => {
  const { google, deps } = await setup();
  const body = { ...newStoryBody, record: { story_id: STORY, grantee_user_id: SITTO } };

  await handle(post(body), deps);

  assert.equal(google.sent.length, 0);
});

Deno.test("someone joined: the owner is told, not an owner about themselves", async () => {
  const { google, store, deps } = await setup();
  store.myTokens = [{ token: "owner", platform: "ios", locale: "en", show_names: true }];

  await handle(post(joinedBody), deps);
  assert.equal(google.sent[0].notification.body, "Nour joined the family");
  assert.deepEqual(google.sent[0].data, { type: "member_joined" });

  const second = await setup();
  second.store.role = "owner";
  await handle(post(joinedBody), second.deps);
  assert.equal(second.google.sent.length, 0);
});

Deno.test("an unregistered token is deleted", async () => {
  const { google, store, deps } = await setup();
  google.unregistered.add("phone-a");

  assert.equal((await handle(post(newStoryBody), deps)).status, 200);
  assert.deepEqual(store.deleted, ["phone-a"]);
  assert.equal(google.sent.length, 1);
});

Deno.test("429 and 5xx are retried with backoff", async () => {
  const { google, waits, deps } = await setup();
  google.answers["phone-a"] = [429, 503, 200];

  assert.equal((await handle(post(newStoryBody), deps)).status, 200);
  assert.equal(google.sent.length, 2);
  assert.deepEqual(waits, [250, 500]);
});

Deno.test("retries stop; the claim is released so a retry can send", async () => {
  const { google, store, waits, deps } = await setup();
  google.answers["phone-a"] = [500];
  google.answers["phone-b"] = [500];

  assert.equal((await handle(post(newStoryBody), deps)).status, 503);
  assert.equal(waits.length, 4);
  assert.equal(store.claimed.size, 0);
  assert.deepEqual(store.deleted, []);

  google.answers = {};
  assert.equal((await handle(post(newStoryBody), deps)).status, 200);
  assert.equal(google.sent.length, 2);
});

Deno.test("a bad message deletes no token and keeps the claim", async () => {
  const { google, store, deps } = await setup();
  google.answers["phone-a"] = [400];
  google.answers["phone-b"] = [400];

  assert.equal((await handle(post(newStoryBody), deps)).status, 200);
  assert.deepEqual(store.deleted, []);
  assert.equal(store.claimed.size, 1);
});

Deno.test("no access token: 503 and nothing claimed", async () => {
  const { google, store, deps } = await setup();
  google.oauthStatus = 500;

  assert.equal((await handle(post(newStoryBody), deps)).status, 503);
  assert.equal(store.claimed.size, 0);
});

Deno.test("who may call it", async () => {
  const { google, deps } = await setup();
  assert.equal((await handle(new Request("https://example.test/notify"), deps)).status, 405);
  for (const secret of [null, "", "x".repeat(40), SECRET + "x"]) {
    assert.equal((await handle(post(newStoryBody, secret), deps)).status, 401);
  }
  assert.equal(google.sent.length, 0);
});

Deno.test("without its secrets it does nothing", async () => {
  const { deps } = await setup();
  const exploding = {
    get store(): Store {
      throw new Error("the database must not be touched");
    },
  };
  for (const off of [{ secret: null, fcm: deps.fcm }, { secret: SECRET, fcm: null }]) {
    const response = await handle(post(newStoryBody), Object.assign(exploding, off) as Deps);
    assert.equal(response.status, 503);
  }
  for (const bad of [undefined, "", "not json", "{}", '{"project_id":"../x"}']) {
    assert.equal(parseServiceAccount(bad), null);
  }
});

Deno.test("hostile bodies", async () => {
  const { google, deps } = await setup();
  const cases: [unknown, number][] = [
    ["not json", 400],
    ["null", 400],
    ["[]", 400],
    [{ record: "x" }, 400],
    ["x".repeat(20_000), 413],
    [{ ...newStoryBody, type: "DELETE" }, 200],
    [{ ...newStoryBody, table: "profiles" }, 200],
    [{ ...newStoryBody, record: { story_id: 5, grantee_user_id: ME } }, 200],
    [{ ...newStoryBody, record: { story_id: "../../x", grantee_user_id: ME } }, 200],
    [{ ...newStoryBody, record: { story_id: STORY, grantee_user_id: "x,user_id.neq.y" } }, 200],
    [{ ...joinedBody, record: { id: ["a"] } }, 200],
  ];
  for (const [body, status] of cases) {
    assert.equal((await handle(post(body), deps)).status, status);
  }
  assert.equal(google.sent.length, 0);
});

Deno.test("a failed token clean-up does not undo what was sent", async () => {
  const { google, store, deps } = await setup();
  google.unregistered.add("phone-a");
  store.deleteToken = () => Promise.reject(new Error("database"));

  assert.equal((await handle(post(newStoryBody), deps)).status, 200);
  assert.equal(store.claimed.size, 1);
});
