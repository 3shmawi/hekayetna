// The one thing a speech-to-text service has to do. No service is chosen yet
// (docs/designs/10-transcripts.md, "Owner decisions"), so the registry below is
// empty and the function answers 503. An adapter is one file that implements
// TranscriptionProvider, plus one line in `providers`
// (docs/features/transcripts.md, "Adding a provider").

export interface TranscriptionInput {
  audio: Uint8Array;
  contentType: string;
  /** A BCP-47 tag such as "ar", or null to let the service detect it. */
  languageHint: string | null;
  /** Aborts when the call takes too long. Pass it to `fetch`. */
  signal: AbortSignal;
}

export interface TranscriptionProvider {
  /** Lower case, the same as transcription_service.provider. */
  readonly name: string;
  /** The largest file the service takes, if it has a limit. */
  readonly maxBytes?: number;
  /**
   * The words with their times. The result is treated as untrusted input
   * (logic.ts, `normalizeSegments`). Throw on failure; the message is never
   * logged or stored.
   */
  transcribe(input: TranscriptionInput): Promise<{ language?: unknown; segments: unknown }>;
}

/**
 * Builds an adapter from the function's secrets; null when its own secret is
 * missing.
 */
export type ProviderFactory = (env: (name: string) => string | undefined) => TranscriptionProvider | null;

/** Every adapter this build knows. Empty on purpose. */
export const providers: Readonly<Record<string, ProviderFactory>> = {};
