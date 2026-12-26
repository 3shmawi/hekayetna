// deno test --no-remote --allow-read supabase/functions/transcribe-story/
// Fakes only: nothing here reaches a network, a database or a provider.
import { handle, type Job, normalizeSegments, readConfig, run, sameSecret, secretHeader, type Store } from "./logic.ts";
import { type ProviderFactory, providers, type TranscriptionProvider } from "./provider.ts";
import fixture from "./fixtures/fake_output.json" with { type: "json" };

function equal(actual: unknown, expected: unknown, message = "") {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a !== e) throw new Error(`${message} expected ${e}, got ${a}`);
}

function throws(call: () => unknown) {
  try {
    call();
  } catch {
    return;
  }
  throw new Error("expected a throw");
}

const secret = "s".repeat(32);

class FakeStore implements Store {
  calls: string[] = [];
  jobs: Job[] = [{ storyId: "story-1", audioPath: "space/user/story-1/a.m4a", claimToken: "t1" }];
  wanted = true;
  keep = true;
  file: { bytes: Uint8Array; contentType: string } | null = { bytes: new Uint8Array(10), contentType: "audio/mp4" };
  saved: unknown;
  failures: [string, boolean][] = [];

  queue() {
    this.calls.push("queue");
    return Promise.resolve();
  }
  claim(_: string, cap: number) {
    this.calls.push(`claim:${cap}`);
    return Promise.resolve(this.jobs.shift() ?? null);
  }
  stillWanted() {
    this.calls.push("wanted");
    return Promise.resolve(this.wanted);
  }
  download() {
    this.calls.push("download");
    return Promise.resolve(this.file);
  }
  finish(_: Job, __: string, language: string | null, segments: unknown) {
    this.calls.push("finish");
    this.saved = { language, segments };
    return Promise.resolve(this.keep);
  }
  fail(_: Job, kind: string, permanent: boolean) {
    this.failures.push([kind, permanent]);
    return Promise.resolve();
  }
}

const fake = (transcribe: TranscriptionProvider["transcribe"] = () => Promise.resolve(fixture)) =>
  ({ name: "fake", transcribe }) as TranscriptionProvider;

const config = (provider = fake()) => ({ provider, monthlyMinutes: 60, languageHint: "ar" });

const environment: Record<string, string> = {
  TRANSCRIPTION_FUNCTION_SECRET: secret,
  TRANSCRIPTION_PROVIDER: "fake",
  TRANSCRIPTION_MONTHLY_MINUTES: "60",
};
const registry: Record<string, ProviderFactory> = { fake: () => fake() };

const request = (header: string | null, method = "POST") =>
  new Request("http://localhost/transcribe-story", {
    method,
    headers: header === null ? {} : { [secretHeader]: header },
  });

Deno.test("no provider is registered in production", () => {
  equal(Object.keys(providers), []);
});

Deno.test("an unconfigured or unauthorised call touches nothing", async () => {
  const cases: [Record<string, string | undefined>, Record<string, ProviderFactory>, string | null, number][] = [
    [{}, registry, secret, 503],
    [{ ...environment, TRANSCRIPTION_FUNCTION_SECRET: "short" }, registry, "short", 503],
    [environment, registry, null, 401],
    [environment, registry, "wrong", 401],
    [environment, providers as Record<string, ProviderFactory>, secret, 503],
    [{ ...environment, TRANSCRIPTION_PROVIDER: "other" }, registry, secret, 503],
    [{ ...environment, TRANSCRIPTION_PROVIDER: "toString" }, registry, secret, 503],
    [{ ...environment, TRANSCRIPTION_PROVIDER: undefined }, registry, secret, 503],
    [{ ...environment, TRANSCRIPTION_MONTHLY_MINUTES: undefined }, registry, secret, 503],
    [{ ...environment, TRANSCRIPTION_MONTHLY_MINUTES: "0" }, registry, secret, 503],
    [{ ...environment, TRANSCRIPTION_MONTHLY_MINUTES: "-1" }, registry, secret, 503],
    [environment, { fake: () => null }, secret, 503],
  ];
  for (const [env, known, header, status] of cases) {
    const response = await handle(request(header), (n) => env[n], known, () => {
      throw new Error("the store was opened");
    });
    equal(response.status, status, JSON.stringify(env));
    await response.body?.cancel();
  }
  const get = await handle(request(secret, "GET"), (n) => environment[n], registry, () => new FakeStore());
  equal(get.status, 405);
  await get.body?.cancel();
});

Deno.test("a configured call answers with counts only and logs only them", async () => {
  const lines: string[] = [];
  const response = await handle(
    request(secret),
    (n) => environment[n],
    registry,
    () => new FakeStore(),
    (l) => lines.push(l),
  );
  equal(response.status, 200);
  equal(await response.json(), { ready: 1, skipped: 0, failed: {} });
  equal(lines, ['transcribe-story {"ready":1,"skipped":0,"failed":{}}']);
});

Deno.test("a broken database answers 500 without its message", async () => {
  const lines: string[] = [];
  const store = new FakeStore();
  store.queue = () => Promise.reject(new Error("story-1 at https://secret"));
  const response = await handle(request(secret), (n) => environment[n], registry, () => store, (l) => lines.push(l));
  equal(response.status, 500);
  equal(await response.json(), { error: "server_error" });
  equal(lines, ["transcribe-story failed: server_error"]);
});

Deno.test("consent is asked before the audio is read and again when saving", async () => {
  const store = new FakeStore();
  equal(await run(store, config()), { ready: 1, skipped: 0, failed: {} });
  equal(store.calls, ["queue", "claim:60", "wanted", "download", "finish", "claim:60"]);

  const withdrawn = new FakeStore();
  withdrawn.wanted = false;
  equal(await run(withdrawn, config()), { ready: 0, skipped: 1, failed: {} });
  equal(withdrawn.calls.includes("download"), false, "audio read without consent");

  const late = new FakeStore();
  late.keep = false;
  equal(await run(late, config()), { ready: 0, skipped: 1, failed: {} });
});

Deno.test("provider output is cleaned before it is saved", async () => {
  const store = new FakeStore();
  await run(store, config());
  equal(store.saved, {
    language: "ar-EG",
    segments: [
      { startMs: 0, endMs: 4200, text: "إحنا كنا ساكنين في شبرا" },
      { startMs: 4200, endMs: 9000, text: "وكان فيه محطة قطر" },
      { startMs: 9500, endMs: 9500, text: "Sitto made Om Ali" },
    ],
  });
});

Deno.test("bad output, errors, timeouts and files are failures by kind", async () => {
  const outcome = async (store: FakeStore, provider: TranscriptionProvider, options = {}) => {
    const summary = await run(store, config(provider), options);
    return [summary.failed, store.failures, store.saved ?? null];
  };
  equal(await outcome(new FakeStore(), fake(() => Promise.reject(new Error("body: secret")))), [
    { provider_error: 1 },
    [["provider_error", false]],
    null,
  ]);
  equal(await outcome(new FakeStore(), fake(() => Promise.resolve({ segments: "words" }))), [
    { bad_output: 1 },
    [["bad_output", false]],
    null,
  ]);
  let aborted = false;
  const slow = fake((input) => {
    input.signal.addEventListener("abort", () => aborted = true);
    return new Promise(() => {});
  });
  equal(await outcome(new FakeStore(), slow, { providerTimeoutMs: 10 }), [{ timeout: 1 }, [["timeout", false]], null]);
  equal(aborted, true);

  const missing = new FakeStore();
  missing.file = null;
  equal((await outcome(missing, fake()))[1], [["audio_missing", false]]);
  const large = new FakeStore();
  equal((await outcome(large, fake(), { maxBytes: 5 }))[1], [["too_large", true]]);
  equal((await outcome(new FakeStore(), { ...fake(), maxBytes: 5 }))[1], [["too_large", true]]);
});

Deno.test("one run does a bounded number of stories", async () => {
  const many = () => {
    const store = new FakeStore();
    store.jobs = Array.from({ length: 10 }, (_, i) => ({ storyId: `${i}`, audioPath: "p", claimToken: "t" }));
    return store;
  };
  equal((await run(many(), config())).ready, 3);
  let clock = 0;
  equal((await run(many(), config(), { now: () => clock += 20_000 })).ready, 1, "no new job after the window");
});

Deno.test("segments are bounded", () => {
  const one = { startMs: 0, endMs: 1, text: "a" };
  throws(() => normalizeSegments(null));
  throws(() => normalizeSegments([null]));
  throws(() => normalizeSegments([{ ...one, startMs: "0" }]));
  throws(() => normalizeSegments([{ ...one, endMs: Infinity }]));
  throws(() => normalizeSegments([{ ...one, text: 5 }]));
  throws(() => normalizeSegments(Array(5001).fill(one)));
  throws(() => normalizeSegments(Array(2000).fill({ ...one, text: "ش".repeat(1000) })));
  equal(normalizeSegments([{ ...one, text: "a".repeat(5000) }])[0].text.length, 1000);
  equal(normalizeSegments([{ ...one, startMs: 1e12 }])[0].startMs, 86_400_000);
  equal(normalizeSegments([]), []);
});

Deno.test("the secret is compared whole", async () => {
  equal(await sameSecret(secret, secret), true);
  equal(await sameSecret(secret, secret + "x"), false);
  equal(await sameSecret("", secret), false);
});

Deno.test("the language hint is a tag or nothing", () => {
  const hint = (value: string) =>
    readConfig((n) => ({ ...environment, TRANSCRIPTION_LANGUAGE_HINT: value })[n], registry)?.languageHint;
  equal(hint("ar"), "ar");
  equal(hint("ar; DROP"), null);
});
