# 0002 · Local-first data and a fast media pipeline

Status: accepted (2026-12-24) · Where spec 12 was built differently:
[spec 12 → Deviations](../designs/12-local-first-data.md#deviations-as-built-2026-12-24)
Replaces the data-flow parts of `docs/features/architecture.md`; the stack in
`0001-initial-stack.md` (Flutter, Riverpod, go_router, Supabase) stays.

## Context

The owner's bar for the next phase: **"build the app so users can depend
on it"**. In order of importance:

1. An easy, good UI (the approved Home redesign, round 6).
2. Recordings kept on the phone like a voice-recorder app: nothing is lost,
   everything opens instantly, it works without internet.
3. Sending as fast as WhatsApp: tap send, it is gone; the upload finishes on
   its own.
4. Reminders like Google Photos' memories.
5. Private, easy to share, easy to invite and to join, quick to find
   anything.

Today every screen asks Supabase directly (`Future<Result<T>>` repositories
behind `FutureProvider`s). So:

- Every open of the app waits for the network before showing stories. With
  no internet, the feed is an error state.
- Saving a story needs the internet and the form open. `StorySaver.prepare`
  uploads early, but only while the save page is open; leave the page or the
  app and the upload stops.
- Recordings are WAV, 16 kHz mono: about **1.9 MB a minute**. A 20-minute
  story is about 38 MB to upload on a phone connection.
- Listening always streams from a 15-minute signed URL. Hearing the same
  story twice downloads it twice, and nothing plays offline.
- No reminders exist, and there are no push notifications (`PUSH=none`).
- No crash or error reporting (`MONITORING=none`), so failures in the field
  are invisible.

## Decision

Keep the stack. Change how data and media flow:

### 1. The phone is the first source of truth (local-first)

- A local SQLite database through **drift** (2.35.x line, checked on pub.dev
  2026-12-05; `drift_flutter` 0.2.x for the connection) holds everything the
  member can see: families, members, people, relationships, stories and
  their join rows, photos metadata, listening progress, and the outbox.
- **Screens read only from the local database**, through Riverpod
  `StreamProvider`s on drift queries. Opening the app shows the last known
  state instantly, online or not.
- A **sync engine** (`lib/core/sync/`) keeps the database in step with
  Supabase:
  - *Pull*: a `sync_manifest(space_id)` RPC (security invoker, so RLS
    decides) returns the ids and `updated_at` of every row the caller can
    see. The client fetches only changed or new rows, and **deletes local
    rows that are no longer in the manifest**: that is how a revoked share,
    a deleted story or a removal reaches the phone. A family has hundreds to
    a few thousand rows, so a manifest is a few KB.
  - *Push*: every write (create, edit, share, delete) goes into a local
    **outbox** table first, shows in the UI at once, and is sent by the sync
    worker with retries. Ids are client-generated UUIDs, so retries are
    idempotent.
  - When: at launch, on return to the foreground, on connectivity regained,
    after any outbox write, and on pull-to-refresh. Realtime subscriptions
    are not needed for a family app; push notifications (spec 17) trigger
    a sync instead.
- RLS stays the only enforcement. The local database never holds a row the
  server didn't return to this user, and the manifest removes what they
  lost.

### 2. Media moves through a transfer queue, not through screens

- **Capture stays WAV segments.** Crash-safety is proven (spec 02); an AAC
  file cut off by a crash is unreadable, a cut-off WAV is repaired.
- **Compress before sending**: after Done, the joined WAV is encoded on the
  phone to **AAC-LC in M4A, mono, 48 kbps** (about **0.36 MB a minute**,
  5× smaller than today's WAV) by a small native `AudioCompressor` channel
  (iOS `AVAudioConverter`/`AVAssetWriter`, Android `MediaCodec` +
  `MediaMuxer`; hardware encoders, no new package). If compression fails,
  the WAV is sent instead; nothing blocks on it. `record` 7.2.0 can record
  `aacLc` directly, but a crash would lose the open file, so it isn't used
  for capture.
- **Background uploads** through **background_downloader** (9.5.x, checked
  on pub.dev 2026-12-05: iOS `URLSession` background sessions, Android
  WorkManager). The app asks Supabase for a **signed upload URL**
  (`createSignedUploadUrl`; valid 2 hours; storage insert policies still
  apply when it is created), then hands the file to the OS. The upload goes
  on when the app is in the background or the screen is locked. When the
  upload is done, the outbox creates the story row.
- **The story row is created only after its audio is stored and its size
  checked.** Recipients never see a story without audio, and no new column
  is needed. The sender sees the story at once from the local database,
  marked *Sending*.
- Files over 6 MB (about 16 minutes of compressed audio) can later move to
  Supabase's TUS resumable endpoint (chunked, resumes after a lost
  connection; upload URLs valid 24 hours). Plain uploads with whole-file
  retry are enough for the first version (spec 13 measures it).

### 3. Audio is cached like a recorder app

- The sender's own compressed file goes into the cache before the upload
  starts, so they play it instantly while it uploads and offline forever;
  it is never downloaded back.
- Files are written "faststart" (index first), so other members' players
  start after the first few KB of a stream.
- New stories shared with the user download in the background on Wi-Fi
  after each sync (like WhatsApp's media auto-download).
- Other people's stories are downloaded to an app-private cache the first
  time they are played (playback starts from the signed URL while the
  download runs). After that they play from the phone.
- "Keep on this phone" pins a story, a person's stories or everything.
  Pinned files are never evicted. The rest is evicted least-recently-played
  first above a size budget (default 1 GB, changeable in Settings).
- A file is deleted the moment the manifest says the user lost access, and
  on sign-out.

### 4. Reminders are computed on the phone

- Memories ("On this day", anniversaries, birthdays, a story worth
  hearing again) come from the local database and are shown on Home and as
  **local notifications** (`flutter_local_notifications`, inexact schedule:
  no exact-alarm permission on Android 14+). Nothing about them leaves the
  phone.
- "A new story was shared with you" needs the server: **push** through FCM
  and APNs, sent by an Edge Function on a database webhook (spec 17).

### 5. Code structure

```
lib/core/
  local_db/        drift database, tables, DAOs, migrations (schemaVersion)
  sync/            manifest pull, outbox push, SyncStatus, triggers
  media/           AudioCompressor (channel), TransferQueue, AudioCache
  notifications/   local scheduling, permission, tap routing (spec 15)
lib/features/<f>/data/
  <thing>_repository.dart          interface (reads = Stream, writes = Future<Result>)
  local_<thing>_repository.dart    reads drift, writes the outbox
  remote_<thing>_source.dart       Supabase calls, used only by sync
```

The `simple` feature layering (data + presentation) stays. Domain logic
that needs tests without Flutter (sync rules, memory selection, eviction)
lives in pure Dart files under `domain/` folders, as `family/domain/` does
today.

## Options considered

| Option | Why not |
|---|---|
| Keep network-first, add an HTTP cache | Doesn't make writes offline or uploads background; stale reads with no rule for revoked access. |
| PowerSync / ElectricSQL (managed sync for Supabase) | A paid service, another processor of family data, and its own rule language next to RLS. Revisit if the hand-written manifest sync ever becomes the bottleneck. |
| Isar / Hive / ObjectBox | Isar and Hive are no longer actively maintained; drift is SQL, typed, has migrations, and is maintained. |
| Record AAC directly | A crash loses the open file (see spec 02). |
| Opus | `record` writes Opus in CAF on iOS, which doesn't play on Android. |
| Upload with the Supabase client in the app | Stops when the app is suspended; no OS-managed retry. |

## Consequences

- Every feature's repository changes shape (reads become streams). Spec 12
  does this for stories, people and family together, behind the same
  interfaces where possible, so screens change little.
- New on-device data: a database of family content and cached audio, both
  in the app sandbox. `docs/security.md` gets a "Data on the device"
  section (file protection, wipe on sign-out, wipe on access loss). The
  privacy policy says that content is stored on the phone for offline use.
- New packages: `drift`, `drift_flutter`, `background_downloader`,
  `flutter_local_notifications`, and later `firebase_messaging` (spec 17)
  and `sentry_flutter` (spec 18). Each is pinned exactly in its spec's PR,
  with the version and the date checked.
- Tests: the sync rules, outbox, eviction and memory selection are pure Dart
  and fully unit-tested. drift runs in memory in tests (`NativeDatabase.memory()`).

## Sources (checked 2026-12-05)

- Supabase resumable uploads (TUS, 6 MB guidance, 24 h URLs): <https://supabase.com/docs/guides/storage/uploads/resumable-uploads>
- Supabase upload FAQ (signed URL 2 h): <https://supabase.com/docs/guides/storage/uploads/faq>
- Dart `createSignedUploadUrl`: <https://supabase.com/docs/reference/dart/file-buckets-createsigneduploadurl>
- background_downloader (background uploads, URLSession / WorkManager): <https://pub.dev/documentation/background_downloader/latest/>
- drift: <https://pub.dev/documentation/drift/latest/>
- record encoders (aacLc on iOS and Android, Opus in CAF on iOS): <https://pub.dev/documentation/record/7.2.0/>
- Android 14 exact alarms: <https://developer.android.com/about/versions/14/changes/schedule-exact-alarms>
- Supabase push notifications with FCM: <https://supabase.com/docs/guides/functions/examples/push-notifications?platform=fcm>
- just_audio `LockCachingAudioSource` (experimental, local proxy needs cleartext; checked 2026-12-06): <https://pub.dev/documentation/just_audio/latest/>
- Apple `shouldOptimizeForNetworkUse` (moov first): <https://developer.apple.com/documentation/avfoundation/avassetwriter/shouldoptimizefornetworkuse>
- Flutter universal links: <https://docs.flutter.dev/cookbook/navigation/set-up-universal-links>
