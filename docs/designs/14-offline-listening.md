# Spec 14 · Listen anywhere: an audio library on the phone

Status: built 2026-12-24, `audio_cache` on by default since 2026-12-29, not yet checked on devices (see "Deviations") · ADR: [0002](../decisions/0002-local-first-and-fast-media.md)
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
  **Download automatically**: Wi-Fi (default) · Wi-Fi and mobile data ·
  Never (applies to new stories and kept ones; a story you play always
  downloads), **Remove downloaded stories** (your own and kept ones stay;
  it asks once).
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
- **Own recordings play from the phone at once**, even while still
  uploading (spec 13 registers them at stage *ready*).
- **Others: stream fast, keep it for later.** Playing a story without a
  local file starts playback from a fresh signed URL right away (the file
  is "faststart", spec 13, so sound starts after the first few KB) **and**
  starts a background_downloader `DownloadTask` to the cache (the Wi-Fi
  rule doesn't apply to a story the user is playing). The download goes on
  if the user leaves the screen or the app; the next play is local. A
  finished download is checked by size against the object. On a first play
  this fetches the audio twice (about 0.36 MB a minute each); accepted
  because files are small and it happens once.
- **New stories arrive already downloaded** (like WhatsApp's media
  auto-download): after a sync brings stories shared with the user, they
  download in the background on Wi-Fi, newest first, up to 100 MB per sync,
  so most plays are local and work offline. It follows **Download
  automatically** in Settings › Storage (above).
- **Rejected: just_audio `LockCachingAudioSource`** (stream and cache in
  one download). It is still marked experimental and runs a local HTTP
  proxy that needs cleartext traffic allowed on Android and iOS, which the
  security tests forbid (`docs/security.md`). Revisit if it gets an
  HTTPS-free design (checked 2026-12-06, just_audio 0.10.x).
- **Pins**: per story (menu), per person (switch: pins every story they
  narrate, including future ones), everything (switch). Pinned stories
  download in the background, following **Download automatically**.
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

- **AC-0** The sender's story plays from the phone while it is still
  uploading and in airplane mode (integration test); it is never
  downloaded back (unit test on the cache).
- **AC-0b** A 20-minute story from someone else starts playing within 1 s
  on a good 4G connection (manual, in the PR, both platforms); the
  faststart test proves the index is first in files from both platforms.
- **AC-0c** New stories shared with the user download on Wi-Fi after a
  sync, within the 100 MB cap, and respect the setting (unit tests).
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

## Deviations

- **AC-6 deferred: no background playback or lock-screen controls.** It needs
  the `FOREGROUND_SERVICE_MEDIA_PLAYBACK` permission with a Play Console
  declaration by the owner, an exported media service (the security rule
  allows only the launcher activity) and device testing. No package was
  added and no manifest permission changed.
- AC-0b (start within 1 s on 4G) was not measured; nothing was run on a
  device, so real downloads, airplane mode and iOS file protection are
  untested there.
- The design canvas (`R7Offline`) was not opened; the screens follow this
  text and the existing components. **On this phone** is a chip at the end of
  the people rail (the rail has no overflow menu) and filters whether online
  or not.
- Automatic downloads never remove older ones to make room: when the limit
  is full, new stories arrive only by playing or keeping them.
- A story removed with **Remove from this phone** or **Remove downloaded
  stories** isn't downloaded again by itself until it is played or kept.
- "Remove from this phone" isn't offered for a story kept through its person
  or **Keep everything**, nor for your own recordings.
- The card icon and menu are on the new Home (`home_v2`), not the old feed or
  search results.
- A corrupt file is found when loading or playing fails; files are checked by
  size only (no hash).
- The privacy policy (AC-7) is not updated: the repository has no `website/`.

