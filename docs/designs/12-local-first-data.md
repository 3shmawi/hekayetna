# Spec 12 · Local-first data: instant, offline, always in step

Status: built (2026-12-24), on by default since 2026-12-29; the offline banner below was removed then · ADR: [0002](../decisions/0002-local-first-and-fast-media.md)
PR title: `feat: stories and family open instantly and work offline (local database and sync)`
Branch: `feat/12-local-first-data` · Depends on: 11 · Flag: `local_first` (on for everyone since 2026-12-29, owner's request; a remote `false` switches it off)

## Why

Today every screen waits for Supabase: no internet means no stories, and
every launch shows skeletons. A family archive must open instantly and work
on a plane or in a village with bad coverage. Writes (edit a title, share a
story, add a person) must never be lost because the connection dropped.

## Design references

No new screens. The sync state shows in three places, drawn on
`#artboard-R7Sending` (canvas in spec 11):
- the global offline banner ("You're offline. Stories you have are here;
  changes will be sent later.");
- a small "Waiting to send" line on an item whose change is in the outbox;
- pull-to-refresh on Home, Family and a person's page.

## Code to read first

`lib/features/stories/data/**`, `lib/features/family/data/**`,
`lib/features/photos/data/**`, `lib/app/app_providers.dart`,
`lib/features/stories/presentation/story_providers.dart`,
`lib/core/network/result.dart`, `lib/core/backend/backend.dart`,
`lib/core/di/dependencies.dart`, `supabase/migrations/0003_*` to `0011_*`,
`docs/features/database-design.md`.

## Scope

### 1. Local database (`lib/core/local_db/`)

- `drift` + `drift_flutter`, exact versions pinned in the PR (2.35.x and
  0.2.x on 2026-12-05; check again and write the date).
- Tables mirror what the client reads today: `spaces`, `members`
  (+ display names), `persons`, `relationships`, `stories`,
  `story_narrators`, `story_people`, `story_photos`, `story_recipients`,
  `photos`, `photo_people`. Same column names as Postgres, snake_case.
- Local-only tables: `outbox` (id, kind, payload json, created_at,
  attempts, next_try_at, last_error_kind, state: pending|sending|failed),
  `sync_state` (per table: last manifest hash, last pulled at),
  `listening` (story_id, position_ms, finished_at, updated_at: for "resume"
  and for spec 15).
- The file lives in the app support directory, excluded from iCloud/Google
  backups (the server is the source), with iOS file protection
  `completeUntilFirstUserAuthentication` (uploads run with the phone
  locked). `schemaVersion` starts at 1; every change ships a drift
  migration and a migration test.
- Sign-out and account deletion delete the database file and every cache
  (spec 14) before the auth session ends.

### 2. Backend: the manifest (`supabase/migrations/00NN_sync_manifest.sql`, next free number)

- `updated_at timestamptz not null default now()` on `relationships`,
  `photos`, `family_memberships` (they don't have one), with the usual
  touch trigger on update.
- Touch triggers so a story's `updated_at` changes when its
  `story_narrators`, `story_people`, `story_photos` or `story_recipients`
  rows change (insert/delete), and a photo's when `photo_people` changes.
- `sync_manifest(p_space uuid) returns jsonb`, **security invoker** (RLS
  decides every row): `{ "stories": [[id, updated_at]…], "persons": …,
  "relationships": …, "members": …, "photos": … }` for that space.
- pgTAP (`supabase/tests/sync_manifest.test.sql`): a member sees exactly
  the stories they can access; a private story of another member is absent;
  after removal the manifest is empty; a revoked grant drops the story; a
  touched join row changes the story's `updated_at`; `anon` gets an error.

### 3. Sync engine (`lib/core/sync/`)

Pure Dart rules in `sync_plan.dart` (unit-tested without Flutter), the
I/O in `sync_engine.dart`:

1. **Pull**: call `sync_manifest`; compare with local ids and
   `updated_at`; fetch rows that are new or newer in batches of 100
   (`in('id', …)`, RLS applies); write them and their join rows in one
   drift transaction; **delete local rows missing from the manifest**
   (and, through spec 14, their cached audio).
2. **Push**: run the outbox in order, one op at a time per row id. Each op
   is an idempotent call (client UUIDs; upserts; deletes that accept
   "already gone"). Network, timeout and 5xx: retry with backoff (2 s,
   10 s, 1 min, 5 min, then every 15 min). Permission, validation or not
   found: mark the op `failed`, drop it, let the next pull restore the
   server's truth, and tell the user once ("Couldn't save your change to
   'The first Om Ali'. Try again"), with Retry on the item.
3. **When**: app start (after the first frame), back to the foreground,
   connectivity regained, every outbox write, pull-to-refresh, a push
   notification (spec 17). Never more than one run at a time; a request
   during a run schedules one more run after it.
4. `SyncStatus` (Riverpod): idle / syncing / offline / failed(n) for the
   banner and tests.

Conflicts: the server is the last writer. An edit made offline is sent
later and wins over older server data; if the story was deleted or the
user lost access meanwhile, the op fails as above and the item disappears
on the next pull.

### 4. Repositories

- Interfaces keep their names. Reads become streams:
  `Stream<List<Story>> watchStories(String spaceId, {StoryFilter? filter})`,
  `Stream<Story?> watchStory(String id)`, `watchPersons`, `watchMembers`,
  `watchRelationships`, `watchPhotos`. Writes stay `Future<Result<T>>`
  but write locally + outbox and return at once.
- `Local<Thing>Repository` (drift + outbox) is what providers hand out.
  `Remote<Thing>Source` keeps today's Supabase code (with `guard`) and is
  used only by the sync engine.
- Providers: `StreamProvider.family` instead of `FutureProvider.family`.
  Screens keep their four states: loading = "database empty and first
  pull running"; error = "database empty and the pull failed"; with data,
  errors only show in the banner.
- Demo mode seeds the local database from the demo repositories at start;
  the sync engine is off.
- Story creation stays on `StorySaver` until spec 13 moves it to the
  outbox (the row may only exist after its audio, see ADR 0002).

### 5. Migration of existing users

First launch with the flag on: empty database → a full pull with the Home
skeletons; later launches are instant. Drafts (`drafts.json`) are not
touched.

## Acceptance criteria

- **AC-1** With the flag on, Home, story page, Family and person pages read
  only from drift (test: the remote source isn't called while rendering).
- **AC-2** Airplane mode: the app opens to the last known Home in under
  300 ms after the first frame on a mid-range Android (manual measurement in
  the PR, with the device named), plays cached audio (spec 14) and edits
  queue in the outbox.
- **AC-3** Revocation: a story the user lost access to disappears on the
  next sync (unit test with a fake remote; integration test with two demo
  users is optional).
- **AC-4** Outbox: retries with backoff on network errors; a permission
  error drops the op, restores server truth and shows the message (unit
  tests with a fake clock).
- **AC-5** pgTAP for the manifest and the triggers (section 2), green in CI.
- **AC-6** Sign-out deletes the database and caches (test).
- **AC-7** drift migration test (schema v1 created from scratch matches the
  generated schema).
- **AC-8** Existing tests keep passing; repository tests are rewritten for
  local + remote halves; coverage at or above the gate.
- **AC-9** `docs/features/architecture.md`, `database-design.md` and
  `security.md` ("Data on the device") updated.

## Analytics

`sync_completed` {ms_bucket, changed_bucket}, `sync_failed` {kind},
`outbox_op_failed` {kind, reason}. Never ids or names.

## Out of scope

Sending new stories (13), audio cache (14), push-triggered sync (17),
Realtime subscriptions (not planned).

## Deviations (as built, 2026-12-24)

- (a) One generic table of JSON rows instead of one table per entity, so a
  new backend column needs no local migration; filters run in Dart.
- (b) Repository reads stay `Future<Result<T>>` and providers run again on
  the store's change events, instead of `Stream` getters.
- (c) Demo mode keeps its in-memory repositories.
- (d) Photos are created online only.
- (e) On a refused change the message carries the **Retry** action instead of
  the item.
- (f) Pull-to-refresh is on Home and the story feed; the Family tab and a
  person's page have none yet (they update with each sync).

Not yet measured: AC-2's 300 ms on a real Android phone.

