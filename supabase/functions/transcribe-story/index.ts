// Turns stories into words (spec 10). Called on a schedule with the header
// `x-transcribe-secret`; the platform's JWT check is off for this function
// only (supabase/config.toml) because the caller is not a signed-in member.
// Inert until a provider adapter exists (provider.ts) and the secrets are set:
// it answers 503 and touches nothing. Setup: docs/release.md → "Transcripts".
// Deployed on merge by .github/workflows/supabase.yml.
import { createClient } from "npm:@supabase/supabase-js@2.118.0";
import { handle, type Store } from "./logic.ts";
import { providers } from "./provider.ts";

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

function openStore(): Store {
  const db = createClient(Deno.env.get("SUPABASE_URL")!, secretKey(), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  // Errors are rethrown bare: their text can hold ids and paths.
  const rpc = async <T>(name: string, args: Record<string, unknown>): Promise<T> => {
    const { data, error } = await db.rpc(name, args);
    if (error) throw new Error("rpc_failed");
    return data as T;
  };
  return {
    queue: async (provider) => {
      await rpc("queue_transcripts", { p_provider: provider });
    },
    claim: async (provider, capMinutes) => {
      const rows = await rpc<{ story_id: string; audio_path: string; claim_token: string }[]>(
        "claim_transcript",
        { p_provider: provider, p_cap_minutes: capMinutes },
      );
      const row = rows?.[0];
      return row ? { storyId: row.story_id, audioPath: row.audio_path, claimToken: row.claim_token } : null;
    },
    stillWanted: (job, provider) =>
      rpc<boolean>("transcript_still_wanted", {
        p_story: job.storyId,
        p_token: job.claimToken,
        p_provider: provider,
      }),
    download: async (path) => {
      const { data, error } = await db.storage.from("story-audio").download(path);
      if (error || !data) return null;
      return { bytes: new Uint8Array(await data.arrayBuffer()), contentType: data.type || "audio/mp4" };
    },
    finish: (job, provider, language, segments) =>
      rpc<boolean>("finish_transcript", {
        p_story: job.storyId,
        p_token: job.claimToken,
        p_provider: provider,
        p_language: language,
        p_segments: segments,
      }),
    fail: async (job, kind, permanent) => {
      await rpc("fail_transcript", {
        p_story: job.storyId,
        p_token: job.claimToken,
        p_kind: kind,
        p_permanent: permanent,
      });
    },
  };
}

Deno.serve((req) => handle(req, (name) => Deno.env.get(name), providers, openStore));
