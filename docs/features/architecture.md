# Flutter architecture

Status (2026-12-24): **spec 12 is built** — stories and family can be read
from the phone and synced, behind the `local_first` flag (on in dev and
staging, off in prod until a week in staging). Spec 13 is built behind
`fast_send`; with it off, media is still as below ("What exists"). Spec 14 is built
behind `audio_cache`. Before spec 12 the app was network-first.
**Plan v2** moves the app to local-first data and a background media
pipeline: decision in [ADR 0002](../decisions/0002-local-first-and-fast-media.md),
built by specs 12–18 (`docs/designs/README.md` → "Plan v2"). Update this
file in each of those PRs so it always says what the code does.

## Stack

The stack from [ADR 0001](../decisions/0001-initial-stack.md) and `CLAUDE.md`
stays: Flutter (FVM), Riverpod, go_router, Supabase (auth, Postgres with
RLS, Storage), PostHog, simple feature layering (`data/` + `presentation/`,
pure-Dart rules in `domain/`). Versions live in `pubspec.yaml`; each new
package is pinned in the PR that adds it, with the date it was checked.

Plan v2 adds (each in its spec's PR): `drift` + `drift_flutter` (12),
`background_downloader` (13), an audio background package (14),
`flutter_local_notifications` + `timezone` + `flutter_timezone` (15),
`app_links` + `play_install_referrer` (16), `firebase_messaging` (17),
`sentry_flutter` (18).

## What exists (main, 2026-12-05)

- Screens read through `FutureProvider`s from repositories that call
  Supabase directly (`supabase_<thing>_repository.dart`, `Future<Result<T>>`
  via `guard`). No network → the error state with retry.
- Recording: WAV segments written as they are captured, joined on Done,
  safe across crashes, calls and screen lock (spec 02,
  `features/recording.md`). `StorySaver` uploads while the save form is
  open.
- Playback streams from a 15-minute signed URL (`just_audio`).

## Local-first data (spec 12, built 2026-12-24)

With `local_first` on (read once at start-up; never in demo mode; on for
everyone since 2026-12-29, a remote `false` in PostHog switches it off):

- `lib/core/local_db/`: drift database `<app support>/local/`, schema v3 since spec 14.
  One table of JSON rows (kind, id, space, manifest stamp, body), an outbox,
  a meta table (whose data, last pull) and listening positions.
  `LocalStore` is the only reader and writer and announces what changed.
- `lib/core/sync/`: `SyncEngine` pushes the outbox in order (backoff; a
  refused change is set aside and the server's row restored), then pulls:
  `sync_manifest` → fetch new or changed rows → delete the ones no longer
  listed. One run at a time.
- `Local{Story,Family,Photo}Repository` serve reads from the store and queue
  offline edits (story edit and delete, add and edit a person, add and
  confirm a relationship). Joining, inviting, removing members, your name,
  new stories and new photos still need the server.
- Providers keep returning `Future`s and run again on the store's change
  events (`refreshOnChange`, `lib/app/sync_providers.dart`).
- `lib/app/sync_triggers.dart` syncs at start, on resume and when the
  connection returns, and reports a refused change with **Retry**. There
  is no offline banner (removed 2026-12-29): a "Waiting to send" line marks
  unsent changes, and pull-to-refresh while offline shows a short message.
- Sign-out and account deletion send what waits (a few seconds at most),
  then erase the database.

Analytics: `sync_completed` {`ms_bucket`, `changed_bucket`}, `sync_failed`
{`kind`}, `outbox_op_failed` {`kind`, `reason`}. Never ids, names or titles.

Differences from the spec: `docs/designs/12-local-first-data.md` →
"Deviations".

## Send in one tap (spec 13, built 2026-12-24)

With `fast_send` on (needs `local_first`): `lib/core/media/` holds
`TransferQueue` (stages stored in the database, resumed at start, on resume
and on reconnect by `SyncTriggers`), `AudioCompressor` (platform channel
`com.mohager.hekayetna/audio_compressor`), `faststart` (MP4 index first),
`BackgroundUploader` (`background_downloader`, signed upload URL),
`TransferRemote` and `AudioCache` (the files; the player uses them before
the network). The queue writes the story row itself, after draining the
outbox. Providers: `lib/app/transfer_providers.dart`. The package needs
iOS 14 (the app's minimum moved from 13).

## Offline listening (spec 14, built 2026-12-24)

With `audio_cache` on (needs `local_first`; on for everyone since 2026-12-29,
a remote `false` in PostHog switches it off):

- `lib/core/media/audio_library.dart`: `AudioLibrary` keeps stories on the
  phone. It downloads what is played, new and kept stories (two at a time),
  checks each file's size, evicts, and deletes on access loss.
- `download_plan.dart` and `eviction_plan.dart`: the two decisions, pure.
- `audio_downloader.dart`: `background_downloader` `DownloadTask`, group
  `story-audio`, task id `audio-<story id>`, into `<story id>.part`.
- `lib/app/audio_providers.dart`: the library, the shelf the screens read,
  and resume positions (`ListeningStore`, table `listening`).
- A successful sync (`SyncEngine.completed`) and Wi-Fi coming back
  (`connectionKindProvider`) start the automatic downloads.

## Target (plan v2)

```
            ┌─────────── screens (Riverpod StreamProviders) ───────────┐
            │  read: drift queries          write: repository → outbox │
            └───────────────┬──────────────────────────┬───────────────┘
                            │                          │
                 lib/core/local_db  (SQLite via drift, the source of truth)
                            │                          │
             lib/core/sync  │ pull: sync_manifest RPC  │ push: outbox, retries,
                            │ diff + delete lost rows  │ client UUIDs
                            └──────────── Supabase (RLS decides) ──────────┘

 lib/core/media: Recorder (WAV) → AudioCompressor (AAC 48 kbps) → TransferQueue
                 (signed upload URL, OS background upload) → outbox creates the row
                 AudioCache: own + downloaded files, pins, LRU eviction, wipe on access loss
 lib/core/notifications: memories computed on the phone → local notifications
 push (spec 17): FCM data message → sync → story is on the phone before the tap
```

### Rules

1. **Screens read only from the local database.** Opening the app shows
   the last known state instantly; the network only updates it.
2. **Every write goes to the outbox first** and shows at once (state
   *Sending* / *Waiting for internet*). The sync worker sends it with
   retries; ids are client UUIDs, so a retry never makes a duplicate.
3. **RLS is the only access rule.** The phone holds only rows the server
   returned to this user; the manifest pull deletes any row (and its cached
   audio) the user lost access to. Sign-out deletes the database and the
   audio folder.
4. **A story row exists only after its audio is stored and checked.**
   Recipients never see a story without sound.
5. **Media never depends on a screen being open.** Compression and upload
   run in the transfer queue and survive leaving the page, the app going to
   the background and an app restart.
6. **Nothing about reminders leaves the phone.** Memories are picked from
   the local database.

### Code layout

```
lib/core/
  local_db/        drift database, tables, DAOs, schemaVersion migrations
  sync/            SyncEngine, manifest pull, outbox push, SyncStatus, triggers
  media/           AudioCompressor (platform channel), TransferQueue, AudioCache
  notifications/   local scheduling, permission pre-prompt, tap routing
lib/features/<feature>/
  data/<thing>_repository.dart          interface: reads Stream<T>, writes Future<Result<T>>
  data/local_<thing>_repository.dart    reads drift, writes the outbox
  data/remote_<thing>_source.dart       Supabase calls, used only by sync
  domain/                               pure Dart rules (sync diff, eviction, memory picker)
  presentation/                         page (wiring) + view (data + callbacks)
```

Long-lived objects (database, sync engine, transfer queue, cache) are
created once in `lib/core/di/dependencies.dart`.

## Error handling

Unchanged: repositories never throw to the UI; `guard` returns `Result`;
outages are not reported to monitoring (`isOutage`). New for v2: a failed
outbox item or transfer stays visible on its card ("Couldn't send · Try
again") until it succeeds or the user deletes it. Nothing fails silently,
nothing is shown as sent before it is.

## Testing

- Pure Dart (unit): sync diff and delete rules, outbox ordering and
  retries, transfer queue stages, eviction plan, memory picker (fake clock).
- drift in memory (`NativeDatabase.memory()`) for repositories and DAOs.
- Widget + golden tests for every v2 screen state (light/dark × en/ar).
- pgTAP for every migration (`sync_manifest` returns only visible rows;
  `push_tokens` own rows only).
- Integration tests: send while offline then reconnect; play offline after
  one play; revoke a share and see the story and its file disappear.
