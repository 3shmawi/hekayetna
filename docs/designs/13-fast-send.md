# Spec 13 · Send like WhatsApp: small files, background upload, never lost

Status: built 2026-12-24 behind `fast_send`, not yet checked on devices (see "Deviations"; D1–D3 use the defaults) · ADR: [0002](../decisions/0002-local-first-and-fast-media.md)
PR title: `feat: send a story in one tap — it uploads in the background, five times smaller`
Branch: `feat/13-fast-send` · Depends on: 12 · Flag: `fast_send` (dev/staging on)

## Why

Saving a story today means: stay on the save page, keep the internet,
fill in the form, wait for a WAV upload (1.9 MB a minute). People leave the
page, lose signal or lock the phone, and the story waits. WhatsApp's model
is what people expect: tap send, it's in the chat with a clock, it finishes
on its own, and it never disappears.

## Design references (`#artboard-R7Sending`, canvas in spec 11)

- **Send sheet** after Done: the take (play, length), Title (optional,
  with a suggestion), **Who can listen** as three chips (Only me · The
  family · Choose people) with its plain sentence, **Send**, and
  "Add more details" (opens the full form, spec 04).
- **Card states** on Home: *Preparing* (spinner ring around the play
  button), *Sending* (progress ring, "Sending · 40%"), *Waiting for
  internet* (cloud-off icon, "Will send when you're online"), *Couldn't
  send* (terracotta line, "Try again"), *Sent* (a check that fades after
  2 s, then the normal card).
- The sender can play their story in every state (it's on the phone).

## Code to read first

`lib/features/recording/**` (especially `segment_joiner.dart`,
`wav_repair.dart`, `draft_store.dart`, `save_story_page.dart`,
`record_page.dart`), `lib/features/stories/data/story_saver.dart`,
`supabase_story_repository.dart`, `lib/core/sync/**` (spec 12),
storage policies in `supabase/migrations/0005_family_storage.sql`, and
`docs/features/recording.md` ("Faster saving", "Size limit").

## Scope

### 1. Compress on the phone (`lib/core/media/audio_compressor.dart` + native)

- Method channel `com.mohager.hekayetna/audio_compressor`:
  `compress(wavPath, outPath, bitrate: 48000) → {durationMs, bytes}`.
  iOS: `AVAudioFile` read → `AVAssetWriter` AAC-LC M4A, mono, 48 kbps
  (or `AVAudioConverter`). Android: `MediaExtractor`-free PCM read →
  `MediaCodec` (`audio/mp4a-latm`, AAC LC) → `MediaMuxer` MP4. Runs off the
  UI thread; cancellable.
- **Fast start for listeners ("faststart")**: the M4A's index (`moov` box)
  must come before the audio (`mdat`), so a listener's player can start
  after the first few KB instead of fetching the end of the file first.
  iOS: `AVAssetWriter.shouldOptimizeForNetworkUse = true`. Android:
  `MediaMuxer` always writes the index at the end, so a small pure-Dart
  step (`lib/core/media/mp4_faststart.dart`) moves `moov` to the front and
  shifts the `stco`/`co64` chunk offsets; unit-tested on fixture files from
  both platforms (the box order is checked in the test).
- Upload with `contentType: audio/mp4` and a long `cacheControl`
  (the file never changes; a new take is a new story id).
- Output must play in `just_audio` on both platforms and in a browser
  (`audio/mp4`). A test file round trip is in the native tests and in an
  integration test on both CI platforms.
- Any failure (codec missing, odd device): send the WAV as today and report
  the failure to monitoring once (no user message).
- The waveform is computed from the joined WAV (decode PCM peaks into 60
  values) for every take, so restarts no longer lose it.

### 2. The send sheet (`SendStorySheet`)

- Opens on **Done** (record screen) and after picking an uploaded file.
- Title: optional. Empty sends with the suggestion
  "{narrator} · {date}" ("ستو فاطمة · ٥ ديسمبر"); the user can edit it
  later.
- Who can listen: D2 default below. The sentence under the chips is the
  existing `visibility_sentence.dart`.
- **Send** closes the sheet and returns to Home at once, where the card
  appears at the top with *Preparing*. "Add more details" opens the full
  form (spec 04 `SaveStoryPage`); its Save also goes through the queue.

### 3. Transfer queue (`lib/core/media/transfer_queue.dart`)

A drift table `transfers` (spec 12's database) holds one job per story:
`story_id, draft_id, wav_path, m4a_path, bytes, sha256, storage_path,
stage, attempts, last_error_kind, updated_at`. Stages:

`queued → compressing → ready → uploading → uploaded → saving_row → done`
(+ `waiting_network`, `failed`).

1. **compressing**: join (existing `SegmentJoiner`), compress, hash, size
   check (100 MB, `AudioFormat.maxBytes`).
2. **uploading**: `createSignedUploadUrl(storage_path)` (needs network and
   the session; storage insert policies apply), then a
   **background_downloader** `UploadTask` (method and body as the signed
   upload endpoint needs — confirm against `storage_client`'s
   `uploadToSignedUrl` for the pinned version in the PR's first commit,
   AC-1) with `retries: 3` and progress updates. The task survives the app
   going to the background and the screen locking (iOS background
   `URLSession`, Android WorkManager).
3. **uploaded**: check the object's size equals the local size
   (`audioSize`); a mismatch deletes the object and uploads again once.
4. **saving_row**: the outbox op `create_story` (spec 12) inserts the
   story, narrators, people, photos and recipients (the existing
   `createStory`, idempotent by story id).
5. **done**: delete the WAV segments and the draft.

**The sender never waits for their own story** (like WhatsApp): at stage
**ready** (compression finished) the M4A is moved to
`audio/<story_id>.m4a` and registered in the audio cache (spec 14) as
`source: own`, pinned, *before* any upload starts. From that moment every
play of that story, on any screen, uses the local file: while it is
uploading, offline, and forever after. It is never downloaded back. Before
**ready** (seconds), the card plays the joined WAV. If the user deletes the
story, the file goes with it.

Rules:
- One job per story, at most two uploads at a time.
- A signed URL older than 100 minutes is never used; a fresh one is asked
  for (they last 2 hours).
- Offline at any stage: `waiting_network`, resumed on connectivity.
- The upload reads the cached file in place; nothing is copied twice.
- At launch: reconcile jobs with background_downloader's task database
  (a finished task whose callback was missed moves to `uploaded`).
- Errors with a clear cause (413 too large, 401/403 after a session
  refresh, out of storage) → `failed` with the message; everything else
  keeps retrying with the spec 12 backoff.
- **Delete** while sending cancels the task, deletes an uploaded object
  (owner path, existing policy) and drops the job and the local story.
- **Edit** while sending edits the pending `create_story` op.
- The draft is deleted only at **done**. Until then the original WAV
  segments stay; a crash at any stage resumes from the stage stored.
- Photos attached to the story go through the same queue (no compression).

### 4. Remove the old path

`StorySaver.prepare` (upload while the form is open) and the blocking save
are replaced by the queue when the flag is on; with the flag off the old
path stays, untouched, for one release.

## Acceptance criteria

- **AC-1** First commit: a short note in the PR on the signed-upload
  request shape and a test upload from an integration test to a local
  Supabase (or the staging project).
- **AC-2** Compression: a 10-minute 16 kHz WAV becomes an M4A of
  3.3–4.0 MB in under 3 s on a mid-range Android and an iPhone 12 or
  newer (measured in the PR with the devices named); it plays on both and
  in Chrome.
- **AC-3** Tap Send → the card is on Home in under 300 ms with *Preparing*
  (widget test with a fake queue).
- **AC-4** Lock the phone right after Send: a 20-minute story finishes
  uploading and appears for a second family member (manual, both
  platforms, results in the PR).
- **AC-5** Kill the app at each stage (test with a fake compressor,
  uploader and remote): the job resumes and the story is created exactly
  once; the draft survives until *done*.
- **AC-6** Offline Send: *Waiting for internet*; back online it sends.
- **AC-7** Card states match `R7Sending` in light/dark × en/ar (goldens).
- **AC-8** Fallback: compressor failure sends the WAV (unit test).
- **AC-9** Size mismatch after upload re-uploads once, then fails with the
  message (unit test).
- **AC-10** Integration test (demo style): record 10 s, Done, type a title,
  Send, see the card sending then sent, play it.
- **AC-11** `docs/features/recording.md` rewritten for the new flow
  (remove "Faster saving" and the blocking save), `security.md` (signed
  upload URLs, files on the device).

## Analytics

`story_send_tapped` {has_title, visibility}, `story_sent` {ms_bucket,
bytes_bucket, compressed}, `story_send_failed` {stage, kind},
`story_send_retried`. No names, titles or paths.

## Owner decisions (defaults used until answered)

- **D1 Title at send**: optional with a suggestion (default) · or required.
- **D2 Who can listen at send**: always starts at **Only me** (default:
  private by default, never a habit that leaks) · or the last choice.
- **D3 Bitrate**: 48 kbps mono AAC (default; speech sounds natural, 0.36 MB
  a minute) · 64 kbps (0.48 MB a minute).

## Later (not in this spec)

- Upload sealed segments while still recording (send finishes the moment
  you tap Done).
- TUS resumable uploads for files over 6 MB, if AC-4 shows retries of
  whole files on weak networks.

## Deviations

- The story id is a random v4 kept with the job (one job per draft), not
  derived from the audio's content; no SHA-256 is computed.
- The row is saved by the queue itself, after the outbox drains, not as an
  outbox operation.
- After a background upload, iOS and Android insert the row when the app
  next gets CPU time, not from the background.
- Photos chosen in "Add more details" still upload online only, as before.
- `background_downloader` 9.7.1 needs iOS 14, so the app's minimum iOS moved
  from 13.0 to 14.0.
- The waveform has 60 bars (the recorder's in-memory one had 64; the
  database accepts up to 128).
- The card states are on the new Home (`home_v2`) and the story page, not on
  the old feed.
- The design canvas was not opened; the screens follow this text and the
  existing components. On iOS the *Waiting* icon is a slashed Wi-Fi
  (`CupertinoIcons` has no slashed cloud).
- AC-1, AC-2 and AC-4 were not measured on devices; neither native encoder
  has been compiled or run.

