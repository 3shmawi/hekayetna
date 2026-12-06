# Spec 14 · Listen anywhere: an audio library on the phone

Status: ready for review · ADR: [0002](../decisions/0002-local-first-and-fast-media.md)
PR title: `feat: stories play offline — a recorder-style library on the phone`
Branch: `feat/14-offline-listening` · Depends on: 12, 13 · Flag: `audio_cache`

## Why

A voice recorder app never makes you wait for your own recordings. Today
every play streams from a 15-minute signed URL: the same story downloads
again each time, nothing plays offline, and an elder on a weak connection
hears buffering. Families also want "keep Sitto's stories on my phone".

## Design references (`#artboard-R7Offline`, canvas in spec 11)

- Card: a small "on this phone" icon (arrow-down-to-line) after the
  duration when the file is cached; nothing when it isn't.
- Preview menu (spec 11) gains **Keep on this phone** / **Remove from this
  phone**.
- Person page: **Keep their stories on this phone** switch.
- Settings → **Storage**: space used ("Stories on this phone: 412 MB"),
  the limit (500 MB · 1 GB · 2 GB · 5 GB), **Keep everything** switch,
  **Download only on Wi-Fi** switch (on by default), **Remove downloaded
  stories** (keeps your own and pinned ones? asks).
- Home filter chip in the people rail's overflow: **On this phone** (shows
  only playable-offline stories when offline).

## Code to read first

`lib/features/stories/player/**`, `lib/core/media/**` (spec 13),
`lib/core/local_db/**` (spec 12), `lib/features/settings/**`.

## Scope

### 1. `AudioCache` (`lib/core/media/audio_cache.dart`)

- Files in the app support directory `audio/<story_id>.<ext>`, excluded
  from backups, iOS file protection `completeUntilFirstUserAuthentication`.
- drift table `audio_files`: `story_id, path, bytes, sha256?, source
  (own|downloaded), pinned (bool), last_played_at, created_at`.
- **Own recordings**: the M4A from spec 13 is registered as `own`, pinned.
- **Download on play**: playing a story without a local file starts
  playback from a fresh signed URL (as today) **and** a
  background_downloader `DownloadTask` to the cache (Wi-Fi rule doesn't
  apply to a story the user is playing). Next play is local. A finished
  download is checked by size against the object.
- **Pins**: per story (menu), per person (switch: pins every story they
  narrate, including future ones), everything (switch). Pinned stories
  download in the background on Wi-Fi (or any network if the Wi-Fi switch
  is off).
- **Eviction** (pure Dart `eviction_plan.dart`): above the limit, delete
  unpinned downloaded files, least recently played first. Own and pinned
  files never count toward eviction; if they alone exceed the limit,
  Settings says so.
- **Access loss**: when sync (spec 12) deletes a story row, its file is
  deleted in the same run.
- **Sign-out**: everything deleted (spec 12 AC-6 extends to this folder).

### 2. Player

- `AudioPlayerController` picks the local file when present, else URL +
  download. A corrupt local file (decode error) is deleted and the story
  plays from the URL.
- Resume position per story in the `listening` table (spec 12): "Continue
  from 4:51" on the story page when the last session stopped before the
  last 30 s.
- Background playback and lock-screen controls via `just_audio_background`
  (or `audio_service`; pick the maintained one, pin it, date it): title,
  narrator, artwork = app icon. (Deferred from spec 03.)

## Acceptance criteria

- **AC-1** Played once → plays in airplane mode (integration test with a
  local file fake; manual on devices).
- **AC-2** Own recordings play offline right after sending (spec 13 job
  done) and are never evicted (unit test).
- **AC-3** Eviction rules (unit tests: limit, LRU, pins, own).
- **AC-4** Revoked story's file is deleted in the sync that removes it.
- **AC-5** Settings → Storage matches `R7Offline`; sizes are real; the
  remove action asks once.
- **AC-6** Lock-screen controls on iOS and Android (manual, in the PR).
- **AC-7** `docs/features/stories.md`, `security.md` updated; privacy
  policy says audio is kept on the phone for offline listening.

## Analytics

`audio_cached` {source, bytes_bucket}, `audio_cache_evicted` {count_bucket},
`audio_pinned` {scope: story|person|all}, `story_played` {from, local: bool}.
