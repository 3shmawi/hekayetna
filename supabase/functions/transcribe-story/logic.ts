// Everything transcribe-story decides, without Deno or Supabase, so it can be
// tested with fakes (logic_test.ts). Nothing here logs or returns audio, words,
// titles, ids, paths, URLs or a provider's error text: only counts and short
// error kinds.
import type { ProviderFactory, TranscriptionProvider } from "./provider.ts";

export const secretHeader = "x-transcribe-secret";

export interface Config {
  provider: TranscriptionProvider;
  monthlyMinutes: number;
  languageHint: string | null;
}

export type Env = (name: string) => string | undefined;

/** Compares without leaking, through timing, how much of a guess was right. */
export async function sameSecret(a: string, b: string): Promise<boolean> {
  const digest = async (s: string) =>
    new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)));
  const [x, y] = await Promise.all([digest(a), digest(b)]);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

/** The configured provider and budget; null when anything is missing. */
export function readConfig(env: Env, registry: Readonly<Record<string, ProviderFactory>>): Config | null {
  const name = env("TRANSCRIPTION_PROVIDER") ?? "";
  if (!Object.hasOwn(registry, name)) return null;
  const provider = registry[name](env);
  if (!provider || provider.name !== name) return null;
  const minutes = env("TRANSCRIPTION_MONTHLY_MINUTES") ?? "";
  if (!/^[0-9]{1,7}$/.test(minutes) || Number(minutes) <= 0) return null;
  const hint = env("TRANSCRIPTION_LANGUAGE_HINT") ?? "";
  return {
    provider,
    monthlyMinutes: Number(minutes),
    languageHint: languageTag(hint),
  };
}

export function languageTag(value: unknown): string | null {
  return typeof value === "string" && /^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})?$/.test(value) ? value : null;
}

export interface Segment {
  startMs: number;
  endMs: number;
  text: string;
}

export class BadOutput extends Error {}

const maxSegments = 5000;
const maxTextLength = 1000;
const maxTotalBytes = 900_000; // the database allows 1,000,000 as JSON text
const maxMs = 24 * 60 * 60 * 1000;

/**
 * Provider output is untrusted: keeps times in order and inside a day, strips
 * control and direction-override characters, bounds the text and the count.
 */
export function normalizeSegments(raw: unknown): Segment[] {
  if (!Array.isArray(raw) || raw.length > maxSegments) throw new BadOutput();
  const out: Segment[] = [];
  for (const item of raw) {
    if (typeof item !== "object" || item === null) throw new BadOutput();
    const { startMs, endMs, text } = item as Record<string, unknown>;
    if (
      typeof startMs !== "number" || !Number.isFinite(startMs) ||
      typeof endMs !== "number" || !Number.isFinite(endMs) ||
      typeof text !== "string"
    ) {
      throw new BadOutput();
    }
    const clean = [
      ...text
        .replace(/[\p{Cc}\s]+/gu, " ")
        .replace(/[\u202A-\u202E\u2066-\u2069\uFEFF]/g, "")
        .toWellFormed()
        .trim(),
    ].slice(0, maxTextLength).join("");
    if (!clean) continue;
    const start = Math.min(maxMs, Math.max(0, Math.round(startMs)));
    const end = Math.min(maxMs, Math.max(start, Math.round(endMs)));
    out.push({ startMs: start, endMs: end, text: clean });
  }
  out.sort((a, b) => a.startMs - b.startMs);
  if (new TextEncoder().encode(JSON.stringify(out)).length > maxTotalBytes) throw new BadOutput();
  return out;
}

export interface Job {
  storyId: string;
  audioPath: string;
  claimToken: string;
}

/** The database functions of migration 0016 and the audio bucket. */
export interface Store {
  queue(provider: string): Promise<void>;
  claim(provider: string, capMinutes: number): Promise<Job | null>;
  stillWanted(job: Job, provider: string): Promise<boolean>;
  download(path: string): Promise<{ bytes: Uint8Array; contentType: string } | null>;
  finish(job: Job, provider: string, language: string | null, segments: Segment[]): Promise<boolean>;
  fail(job: Job, kind: ErrorKind, permanent: boolean): Promise<void>;
}

export type ErrorKind =
  | "audio_missing"
  | "too_large"
  | "timeout"
  | "provider_error"
  | "bad_output"
  | "server_error";

export interface Summary {
  ready: number;
  skipped: number;
  failed: Partial<Record<ErrorKind, number>>;
}

export interface RunOptions {
  maxJobs?: number;
  /** No new job is started after this long (the platform stops the function). */
  startWindowMs?: number;
  providerTimeoutMs?: number;
  maxBytes?: number;
  now?: () => number;
}

export async function run(store: Store, config: Config, options: RunOptions = {}): Promise<Summary> {
  const {
    maxJobs = 3,
    startWindowMs = 30_000,
    providerTimeoutMs = 90_000,
    maxBytes = 30 * 1024 * 1024,
    now = Date.now,
  } = options;
  const { provider } = config;
  const summary: Summary = { ready: 0, skipped: 0, failed: {} };
  const started = now();
  await store.queue(provider.name);
  for (let i = 0; i < maxJobs && now() - started <= startWindowMs; i++) {
    const job = await store.claim(provider.name, config.monthlyMinutes);
    if (!job) break;
    const failed = async (kind: ErrorKind, permanent = false) => {
      summary.failed[kind] = (summary.failed[kind] ?? 0) + 1;
      // A row that can't be updated is taken again after its claim goes stale.
      await store.fail(job, kind, permanent).catch(() => {});
    };
    let kind: ErrorKind = "server_error";
    try {
      // Consent may have been withdrawn since the claim: ask before the audio
      // is read, and `finish` asks again before the words are saved.
      if (!(await store.stillWanted(job, provider.name))) {
        summary.skipped++;
        continue;
      }
      const file = await store.download(job.audioPath);
      if (!file) {
        await failed("audio_missing");
        continue;
      }
      if (file.bytes.length > Math.min(maxBytes, provider.maxBytes ?? maxBytes)) {
        await failed("too_large", true);
        continue;
      }
      kind = "provider_error";
      const result = await withTimeout(providerTimeoutMs, (signal) =>
        provider.transcribe({
          audio: file.bytes,
          contentType: file.contentType,
          languageHint: config.languageHint,
          signal,
        }));
      const segments = normalizeSegments(result.segments);
      kind = "server_error";
      if (await store.finish(job, provider.name, languageTag(result.language), segments)) {
        summary.ready++;
      } else {
        summary.skipped++;
      }
    } catch (error) {
      if (error instanceof Timeout) await failed("timeout");
      else if (error instanceof BadOutput) await failed("bad_output");
      else await failed(kind);
    }
  }
  return summary;
}

class Timeout extends Error {}

/** Gives up after [ms] even if the call ignores its abort signal. */
async function withTimeout<T>(ms: number, call: (signal: AbortSignal) => Promise<T>): Promise<T> {
  const abort = new AbortController();
  let timer: ReturnType<typeof setTimeout> | undefined;
  const late = new Promise<never>((_, reject) => {
    timer = setTimeout(() => {
      abort.abort();
      reject(new Timeout());
    }, ms);
  });
  try {
    return await Promise.race([call(abort.signal), late]);
  } finally {
    clearTimeout(timer);
  }
}

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

/**
 * The HTTP side. `openStore` is only called for an authorised request with a
 * complete configuration, so an unconfigured project is never touched.
 */
export async function handle(
  req: Request,
  env: Env,
  registry: Readonly<Record<string, ProviderFactory>>,
  openStore: () => Store,
  log: (line: string) => void = console.log,
): Promise<Response> {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const secret = env("TRANSCRIPTION_FUNCTION_SECRET") ?? "";
  // A short secret is a mistake, not a lock.
  if (secret.length < 32) return json({ error: "not_configured" }, 503);
  if (!(await sameSecret(req.headers.get(secretHeader) ?? "", secret))) {
    return json({ error: "unauthorized" }, 401);
  }
  const config = readConfig(env, registry);
  if (!config) return json({ error: "not_configured" }, 503);
  try {
    const summary = await run(openStore(), config);
    log(`transcribe-story ${JSON.stringify(summary)}`);
    return json(summary, 200);
  } catch {
    log("transcribe-story failed: server_error");
    return json({ error: "server_error" }, 500);
  }
}
