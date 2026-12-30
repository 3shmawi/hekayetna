# Feature: recording that survives anything

Spec: [02-recording-recovery](../designs/02-recording-recovery.md).

## What it does
A story take is written to the phone continuously, so an app kill, a call or
a locked screen never loses recorded audio.

- A take is a list of **segments**. A new segment starts on start, on every
  resume and every 30 seconds of recording. `record` 7.2.0 has no ADTS
  encoder on either platform, so both iOS and Android use the spec's
  fallback: **WAV (PCM 16-bit, 16 kHz, mono)** for new takes (speech quality,
  about 32 KB/s; see "Saving without `fast_send`"). A draft recorded before this keeps its
  own rate (below). Rotation stops the old file
  then starts the next; the gap is tens of milliseconds (spec allows < 50 ms).
- The draft index (`drafts.json`) is written **before** the recorder starts,
  on every rotation, pause and resume, and every 5 s while recording. Writes
  are atomic (write then rename).
- On launch (`Dependencies.init` → `DraftRecovery`) a draft left `recording` or
  `paused` becomes `interrupted`: segments are re-measured, a cut-off WAV
  header is repaired, a zero-length last segment is dropped. A draft with no
  audible audio left is removed instead of offered for continuing.
- Interruptions (call, Siri, another app taking the microphone, unplugged
  headphones, capture error) auto-pause with `PauseReason.interruption`.
  Nothing ever resumes by itself.
- Low storage: under 50 MB free at start the take does not start
  (`storage_full` / `AppFailure.storageFull`); every 30 s during a take the
  same check pauses it with `PauseReason.storage`. Free space comes from a
  small native channel (`com.mohager.hekayetna/storage`: Android `StatFs`, iOS
  `volumeAvailableCapacityForImportantUsage`), no extra package.
- Save joins the segments into one WAV (`SegmentJoiner`): PCM is
  concatenated under a single header, so the uploaded size is the sum of the
  segments' audio plus one 44-byte header. Storage path stays
  `<space>/<uid>/<story>/a.wav`, content type `audio/wav`. The local draft is
  deleted only after the story row exists.

## Platform settings
- **iOS**: `UIBackgroundModes` = `audio` only (the `record` docs also list
  `fetch`; add it only if background audio fails without it).
  `NSMicrophoneUsageDescription` in `Info.plist` and in
  `en.lproj` / `ar.lproj` `InfoPlist.strings`.
- **Android**: `RECORD_AUDIO`, `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_MICROPHONE`, `POST_NOTIFICATIONS`, and the
  `flutter_foreground_task` 11.0.3 service declared with
  `foregroundServiceType="microphone"`, not exported. The service only holds
  the process in the foreground and forwards notification button presses;
  capture runs in the main isolate. Notification text follows the phone's
  language; buttons are Pause / Resume and Stop. If the notification
  permission is denied recording still works in the foreground.
- **Google Play**: the foreground service of type `microphone` must be
  declared in the Play Console "Foreground service permissions" form: purpose
  "recording a story the user is telling". The spec asks for this in
  `store/play_app_content.json`, which does not exist in this repository; see
  the PR "Deviations".

## Locked screen and background (fixed 2026-11-30)
- Bug: locking the phone stopped the take and the save page showed 0:00.
  Rotation (every 30 s) stops and restarts the `record` capture; on iOS the
  restart re-activates the audio session (`record_darwin` 2.0.0
  `IosAudioEnvironment.configure` -> `setActive(true)`), which fails in the
  background, so the take went to paused. `_rotate` also left the closed
  segment's duration out of state, so the failure path measured it from the
  new segment's start (about 0 ms).
- Fix: `SegmentedRecorderService.setForeground` (driven by an
  `AppLifecycleListener` in `recorderServiceProvider`): not `resumed` means no
  rotation, the open segment keeps growing (WAV repair and recovery already
  cope); rotation resumes on the next tick in the foreground. The closed
  durations are emitted before the new segment starts.
- The screen is kept awake while recording through `ScreenAwake`
  (`lib/core/device/screen_awake.dart`, `wakelock_plus` 1.8.2, checked on
  pub.dev 2026-11-30): on while `recording`, off on pause, stop, failure and
  discard.
- iOS: `UIBackgroundModes` = `audio` confirmed. `IosRecordConfig` only has
  `categoryOptions` and `allowHapticsAndSystemSoundsDuringRecording`;
  `manageAudioSession(false)` would leave the session to the app, which does
  not help here, so no config change.

## Analytics events (planned, not wired yet)
`recording_started`, `recording_paused` {reason: user|interruption|storage},
`recording_resumed`, `recording_recovered` {segments, minutes_bucket},
`recording_discarded`, `recording_finished` {minutes_bucket}. No names or
titles.

## Tests
`test/features/segmented_recorder_service_test.dart` (AC-1, AC-2, AC-5, AC-10
data), `test/features/draft_recovery_test.dart` (AC-3, AC-8),
`test/features/recording_background_binder_test.dart`,
`test/security/platform_config_test.dart` (AC-9).

## Manual device test (not run yet)
On a real iPhone and a real Android phone: record 2 minutes with the screen
locked; take a phone call mid-recording; swipe the app away mid-recording and
reopen; airplane mode then save (offline state, upload when back online).
Each must keep every second recorded before the event. Results go in the PR.

## Not built yet
The Continue-a-recording screen (AC-6/AC-7 UI) waits for the `RecordResume`
artboard.

## Record and save (spec 04)
Spec: [04-record-and-share](../designs/04-record-and-share.md).

- `RecordPage`/`RecordView` is the recording screen, on Home's background.
  The record button is always on screen: the part above it scrolls, the dock
  (status, button, then Done or Upload) never does.
  - The header is one row (`widgets/record_header.dart`, `RecordHeader`):
    round close, a glass capsule saying who is telling (avatar, "Telling the
    story", name; "Who is telling? / Choose" when nobody is chosen) and,
    before a take, the topic pill (only its icon with enlarged text; a chosen topic shows only its word, so the name keeps the room). A
    paused take with a kept draft reads "Draft saved" in the capsule.
  - Before a take: the last narrator is remembered; the starter-question card (4 generic localized questions,
    hideable by `showPrompts`).
  - During and after a take: the topic pill goes and a chosen narrator is
    fixed (the capsule stays tappable while nobody is chosen); a large timer and, while recording, a 30-bar live
    meter fed by `RecorderService.levels`. The topic can still be set on the
    save page (the send sheet's "More details").
  - Done appears once there is audio.
- Done opens `SaveStoryPage` at `/record/new-story/:draftId`. It replaces the
  old preview screen and the create path of `StoryEditScreen`; the preview
  route no longer exists. The page has a take card (play, Record again,
  Delete, each asking once), title, description, date, year, topic, people,
  photos, the visibility picker with its exact sentence, and a sticky Save.
- `StorySaver` joins segments, uploads audio and photos, creates the story,
  then deletes the draft. A failure keeps the form and draft and offers Retry.
  Re-saving after a save that landed but looked failed updates that story
  with your latest details instead of failing; only a row that isn't your own
  save of this recording is a conflict.
  Offline disables Save and says why. Progress is phase text only: the storage
  API gives no byte percentage.
- The waveform is kept in memory by `RecorderService.waveform`; after a draft
  resume or app restart it is null and the story saves without one.
- Analytics now wired: `story_saved`, `story_save_failed`,
  `recording_take_discarded`, `recording_narrator_changed`.
- Tests: `record_view_test`, `starter_questions_test`, `save_story_page_test`,
  `story_saver_test`, `waveform_builder_test`. The AC-10 integration test and
  pgTAP for migration 0008 are written but not run.

## Upload a recording (added 2026-11-29, owner request)
For a story that was already recorded with another app (a voice note, a
WhatsApp audio saved to Files, an old cassette transfer).

- **Where:** the record screen shows "Upload a recording" as a text button
  under the record button before a take starts (never while recording or
  paused).
- **Flow:** the system file picker (iOS document picker, Android storage
  access framework: no new permissions) → `AudioFileImporter` checks and
  copies the file into the drafts folder as one finished draft
  (`StoryDraft.sourceFileName`) → the same `SaveStoryPage` as a recorded
  take. Its take card shows the file name, a play button, Delete, and
  "Choose another file" instead of "Record again".
- **Checks, before anything is kept:** the format by extension
  (`AudioFormat`: m4a, mp4, aac, mp3, wav, webm, the formats the
  `story-audio` bucket allows), the size (100 MB, the bucket's limit,
  checked by the reported size and again while copying), and that it plays
  (`just_audio` reads a duration > 0). A file that fails leaves no draft and
  no copy; the message says what to do (`AudioFileFailure`, both languages).
- **Upload:** an uploaded take is sent as picked (no WAV joining) and
  stored as `a.<ext>` with its own content type (`audio/mpeg` for MP3,
  `audio/mp4` for M4A, …).
- **Privacy:** nothing new is collected: the file stays on the phone until
  the user saves the story, exactly like a recorded take.
- **Analytics:** `recording_file_imported` {format, minutes_bucket},
  `recording_file_import_failed` {reason}. No file names.
- **Code:** `data/audio_format.dart`, `data/audio_file_picker.dart`,
  `data/audio_file_importer.dart`, `presentation/upload_recording.dart`.
- **Tests:** `test/features/recording/data/audio_file_importer_test.dart`
  (formats, size, unreadable and empty files, hostile names, JSON),
  `record_view_test.dart` (button shown only before a take, disabled while
  preparing), `story_saver_test.dart` (an MP3 is uploaded as `a.mp3`).
- **Not covered by automated tests:** the native picker itself (try it on a
  device: pick an MP3 from Files, save, play it back).

## Size limit and upload timeouts

- On save, a take (joined recording or imported file) over 100 MB (`AudioFormat.maxBytes`) fails as "too large" before any upload; the draft is kept. A failed attempt deletes only the joined temp copy, never segments or an imported file.
- The audio upload is tried once with a size-aware timeout (at least 2 minutes, 32 KB/s, at most 15 minutes), so a slow upload is never doubled by a retry. Size checks and deletes retry once with a 30 s timeout. Storage errors map by status (413 too large, 409 conflict, 400/401/403 unauthorized, 404 not found, 5xx server).
- While a save runs, Delete, Record again and Back are disabled (Back shows "Wait until the story is saved").

## Look (design parity)
- **Record screen** (artboards `Record`, `RecordArDark`; the header is newer
  than the boards): one header row of close, the "who is telling" capsule and,
  before a take, the topic pill; the question card (surface, 1px line, eyebrow, 21/28 question,
  follow-up); the timer, status (red dot while recording), a 260x48 level
  meter and the 150px halo centred in the space that is left; paused shows the
  mic button and "Tap to continue" instead of the meter. Done sits at the
  bottom.
- **Save screen** (artboard `WhoCanListen`): the take card, the Title field,
  tags for narrator, topic and length, "Who can listen?" with the `.hk-vis`
  option cards (name + description; the people chips appear under "Selected
  people"), the `ConsequenceBox`, then the optional details (description,
  date, year, topic, narrators, people mentioned, photos). The theme is the
  app's own (no separate auth palette).

## Send in one tap (spec 13)

Spec and deviations: [13-fast-send](../designs/13-fast-send.md). Flag
`fast_send`, read once at start-up: on in dev and staging, off in production
until the owner turns it on in PostHog. It needs the on-device database
(`local_first`); the card states show on the new Home, which is on by
default. With the flag off, saving works as in "Saving without `fast_send`".

- **Send sheet** (`presentation/send_story_sheet.dart`, `send_story_view.dart`)
  opens from Done and after picking a file: play the take, an optional title
  (empty uses "{narrator} · {date}"), who can listen (Only me · The family ·
  Choose people; **always starts at Only me**) with its sentence, **Send**,
  and "Add more details" (the full form, whose Save also goes through the
  queue). Closing the sheet any other way opens the full form.
- **The queue** (`lib/core/media/transfer_queue.dart`): the story appears on
  Home at once. Then: join the WAV segments, read 60 waveform peaks, compress
  to AAC-LC 48 kbps mono M4A (`MediaCodec` / `AVAssetWriter`), put the MP4
  index first, keep the file in `<app support>/audio/`, upload it to a signed
  upload URL in the background (`background_downloader` 9.7.1), check the
  stored size, create the story row. At most two uploads at once.
- **Never lost:** every stage is stored in the database before its work
  starts, so a kill, a restart or no signal resumes. The draft and its
  segments are deleted only after the story row exists. A story is created
  once (one job per draft, a random v4 id per story).
- **Failures:** no network waits and sends later; server errors back off and
  give up after 10 tries; a 401/403 refreshes the session once; an object of
  the wrong size is uploaded once more; a failed encoder sends the WAV; more
  than 100 MB is refused. "Couldn't send" keeps the story with "Try again".
- **While sending** you can play it, edit its details (the job changes) and
  delete it (the upload stops, the file, draft and anything already on the
  server are removed).
- **The row** is created when the app next runs: after a background upload
  iOS and Android don't promise the app time to do it.
- **Not yet checked on a device:** both native encoders, the background
  upload with a locked phone, compression time and size (spec AC-1, 2, 4).
- Analytics: `story_send_tapped` {has_title, visibility}, `story_sent`
  {ms_bucket, bytes_bucket, compressed}, `story_send_failed` {stage, kind},
  `story_send_retried`. No names, titles, paths or ids.
- Tests: `test/core/media/`, `send_story_sheet_test`, `sending_card_test`,
  `audio_player_local_test`, `local_story_repository_transfer_test`,
  `transfer_providers_test`, `golden/fast_send_golden_test.dart`,
  `integration_test/fast_send_test.dart`.

**Demo & post**
- Hook: "Tap send. Her story finishes uploading by itself."
- Scenario: record, Done, type a title, Send, watch Preparing → Sending →
  Sent on Home, play it (`integration_test/fast_send_test.dart`; the upload
  in it is simulated).
- Caption (EN): Record a story and send it in one tap. It gets smaller on
  your phone and finishes on its own, even if the signal drops.
- Caption (AR, Egyptian): سجّل الحكاية وابعتها بضغطة واحدة. بتصغر على
  موبايلك وبتكمل لوحدها حتى لو النت قطع.
- Hashtags: #Hekayetna #FamilyStories #Flutter #BuildInPublic

## Saving without `fast_send`

How the full form saves while the flag is off.

**Smaller takes.** New takes are recorded at 16 kHz, mono, 16-bit PCM WAV
(`RecordSegmentRecorder.configFor(SegmentFormat.speech)`): 32 KB/s, about
1.9 MB a minute. Before, the plugin defaults were used (`record` 7.2.0:
44.1 kHz, 2 channels, 176 KB/s, about 10.6 MB a minute). `sampleRate` and
`numChannels` are honoured on Android (WAV encoder) and on iOS
(`record_darwin` 2.0.0).
- **Old drafts never mix rates.** `continueDraft` and `resume` read the first
  audio segment's WAV header (`WavRepair.layout`) and record the new segment
  with that draft's sample rate and channels; the joiner refuses mixed
  formats. Only a brand-new draft uses 16 kHz.
- **No fixed rates in the code.** The draft index rebuild, `WavRepair` and the
  joiner all derive duration and sizes from each file's own header.
- `AudioFormat.maxBytes` stays 100 MB. At 32 KB/s that is about 52 minutes of
  16 kHz audio (older 44.1 kHz stereo takes hit it after about 10 minutes).

**Upload while the form is filled in.** `StorySaver.prepare(draft)` does the
part of a save that does not depend on the form: space, join, size check,
SHA-256, the stable story id and path, then the upload (skipped when an
object of the same size is already there). `SaveStoryPage` calls it as soon
as the draft is loaded and the device is online.
- It never creates the story row; only the user's Save does. The storage path
  and policies are unchanged: only the uploader can read an object before a
  story row exists (migration 0005 storage policies, pgTAP tests).
- Calls for the same take (draft id + take signature, and the digest in the
  story id) share one run. `save` uses a matching prepared upload; if it is
  still running, Save waits for it (one upload, the usual busy state). A
  failed prepare is forgotten and `save` runs the full flow, so messages and
  retries are exactly as before. After a definite create failure the saver
  removes the object and forgets the prepare, so a retry uploads again.
- The Supabase client has no upload progress, so the page shows a quiet
  "Getting the recording ready..." then "Ready to save" under the take card.
  A failed prepare shows nothing.
- A changed take (another file, a re-record, delete) discards the old prepare:
  the object is deleted only if no story row uses it (`getStory` is empty;
  an unknown answer keeps it). Deleting a draft on the save page or the resume
  screen does the same.
- Leaving the page without saving keeps the object, because the draft is kept
  and the next Save reuses it. An abandoned draft can leave an object in
  storage until the draft is deleted; the app forgets the early upload on a
  restart, so an object from an earlier run stays until its draft is saved.
- Paths and names are never logged.
- **Analytics:** `story_upload_prepared` {bytes_bucket, ms_bucket}.
- `createStory` writes the narrator, people, photo and recipient rows in
  parallel after the story row exists (they are independent), instead of one
  table after the other.
- **Tests:** `speech_quality_test`, `story_saver_test` (prepare group),
  `save_story_page_test` (early upload group),
  `supabase_story_repository_test` (parallel joins).
