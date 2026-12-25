# Feature: download our stories (export)

Spec 18, section 4. Flag `export_archive`: on in dev and staging, off in
production until the owner turns it on in PostHog. Off means nothing is
visible: no Settings row, and `/settings/export` opens Settings.

## What it does
Settings → **Download our stories** shows how many stories are included and
about how big the file is, then builds one ZIP on the phone and opens the
system share sheet. Progress is "x of n" (getting the recordings, then making
the file), with Cancel. Leaving the page keeps it running while the app is
open; there is no background promise. One export at a time.

## What is in the file
`<App name> - <family name> - <date>.zip`:
- `audio/001 - <title>.m4a` … (the original extension, oldest story first)
- `stories.json`: `version` (1), `exported_at`, `family_name`, and per story
  `title`, `narrators`, `people`, `approximate_date` (`label`, `year`),
  `topic` (`key`, `label`), `visibility` (text), `recorded_at`,
  `duration_seconds`, `recorded_by` (display name), `description`,
  `audio_file`, `missing`
- `README.txt` in the app's language

No photos.

## Privacy
- Only the stories the repository lists for the signed-in member (row level
  security). Just before packing the list is read again: a story removed or
  no longer shared meanwhile has no recording in the file and is listed as
  missing (its title is named).
- No user ids, emails, storage paths, signed URLs, invite codes or tokens
  (asserted in `story_exporter_test.dart`). Titles, descriptions and names are
  what members typed, so they hold whatever was typed.
- The file is **not protected**: anyone who gets it can listen and read it.
  The page says so before Start and when it is ready. A story shared later
  with fewer people stays in files already made.
- Nothing is sent to the server. See [security](../security.md).

## Rules
- A recording already on the phone (offline library or own sent recording) is
  used as it is. Others are downloaded with a fresh 15-minute signed URL into
  the export's own folder: pins, the space limit and the library are untouched.
- Downloads run on Wi-Fi. On mobile data the app asks first, with the size.
  Without permission (or offline) missing recordings are listed as missing.
- A recording that can't be fetched never fails the export; the result says
  how many are missing and offers **Try again** (which downloads them again).
  If not one recording could be added, the export fails instead.
- Free space needed before starting: downloads + 2 × the total size + 10 MB
  (the ZIP, and the copy Android's share sheet makes in `share_plus`).
  Sizes of recordings not on the phone are estimates (48 kbit/s).
- Files live in the cache directory, so they are never backed up and the
  system may clear them. They are removed: at the start of the next export; at
  app start when older than 24 h (half-made ones always); at sign-out,
  account deletion, or when nobody is signed in at start. Cancel removes the
  partial files at once. **Share again** is offered while the file exists.
- File names are cleaned for Windows, macOS, Android and iOS
  (`export_names.dart`): reserved, control and direction characters, device
  names, leading and trailing dots and spaces, at most 80 code points /
  200 UTF-8 bytes without cutting an emoji. Arabic is kept; the number keeps
  names unique.

## Architecture
- `lib/features/export/data/`: `story_exporter.dart` (the run),
  `export_manifest.dart`, `export_names.dart`, `export_zip.dart`,
  `export_files.dart`, `audio_fetcher.dart`.
- `lib/features/export/presentation/`: `export_providers.dart` (state),
  `export_page.dart`, `export_view.dart`, `export_housekeeping.dart`.
- ZIP: `archive` 4.7.1 (`ZipFileEncoder`) in its own isolate. Audio is
  stored, not compressed, copied 1 MB at a time; names are UTF-8; ZIP64 is
  used past 4 GB or 65 535 entries (checked once on Linux, 2026-12-24, with a
  4.4 GB entry and 66 002 entries, read back by Python `zipfile` and `unzip`).

## Analytics events
| Event | When | Properties |
|---|---|---|
| `archive_export_started` | Start or Try again | none |
| `archive_export_finished` | the file is ready | `stories_bucket` (`0-10`, `11-50`, `51-200`, `200+`), `missing` (bool) |
| `archive_export_failed` | it could not be made | `reason` (`noSpace`, `offline`, `fetch`, `other`) |

No names or titles.

## Tests
- `test/features/export/`
- Route: `test/security/deep_link_test.dart`
- Goldens: `test/golden/export_golden_test.dart`
- Integration: `integration_test/export_test.dart`

Not checked on a device or emulator: the Android and iOS builds, the share
sheet (including the iPad anchor and very large files), cancel and resume
when the app is in the background, and the integration test itself.

## Decisions & edge cases
See [spec 18](../designs/18-reliability-and-trust.md) → section 4 notes.

## Demo & post
**Hook (first 2 seconds):** "Every family story, in one file."
**Scenario (what the integration test shows, with beat() pauses):**
1. Settings → Download our stories: how many stories, how big.
2. Start: the file is made.
3. The share sheet (stood in for in the test).

The demo uses the sample family only, never a real person.
**Caption (English):** Your family's voices are yours. Take every story with
you as one file, whenever you like.
**Caption (Egyptian Arabic):** أصوات عيلتك ملكك. خد كل الحكايات معاك في ملف
واحد، وقت ما تحب.
**Hashtags:** #flutter #buildinpublic #familystories

## Copy for owner review

| Key | English | Arabic |
|---|---|---|
| `exportSection` | Your stories | حكاياتكم |
| `exportTitle` | Download our stories | نزّل حكاياتنا |
| `exportIntro` | One file with every story you can hear: the recordings, and who told them. Keep it somewhere safe. | ملف واحد فيه كل حكاية تقدر تسمعها: التسجيلات ومين اللي حكاها. احتفظ بيه في مكان أمان. |
| `exportIncludes` | {count, plural, =1{1 story} other{{count} stories}} · about {size} | {count, plural, =1{حكاية واحدة} =2{حكايتين} few{{count} حكايات} other{{count} حكاية}} · حوالي {size} |
| `exportPrivacy` | The app doesn't protect this file: anyone who has it can listen. Share it only with people you trust. | التطبيق مش هيحمي الملف ده: أي حد معاه يقدر يسمع. ابعته للناس اللي بتثق فيهم بس. |
| `exportStart` | Start | ابدأ |
| `exportGetting` | Getting the recordings | بنجيب التسجيلات |
| `exportPacking` | Making the file | بنجهّز الملف |
| `exportProgress` | {done} of {total} | {done} من {total} |
| `exportKeepOpen` | Keep the app open until it finishes. | سيب التطبيق مفتوح لحد ما يخلص. |
| `exportDoneTitle` | Your file is ready | الملف جاهز |
| `exportShare` | Share | مشاركة |
| `exportShareAgain` | Share again | مشاركة تاني |
| `exportMissing` | {count, plural, =1{1 story couldn't be added. It is named in the file.} other{{count} stories couldn't be added. They are named in the file.}} | {count, plural, =1{فيه حكاية واحدة معرفناش نضيفها، واسمها مكتوب في الملف.} =2{فيه حكايتين معرفناش نضيفهم، وأساميهم مكتوبة في الملف.} few{فيه {count} حكايات معرفناش نضيفهم، وأساميهم مكتوبة في الملف.} other{فيه {count} حكاية معرفناش نضيفهم، وأساميهم مكتوبة في الملف.}} |
| `exportTryAgain` | Try again | حاول تاني |
| `exportNew` | Make a new file | اعمل ملف جديد |
| `exportNoSpace` | Not enough space on this phone. Free about {size} and try again. | المساحة على الموبايل مش كفاية. فضّي حوالي {size} وحاول تاني. |
| `exportNoSpaceWriting` | This phone ran out of space. Free some and try again. | مساحة الموبايل خلصت. فضّي شوية وحاول تاني. |
| `exportOffline` | The recordings couldn't be downloaded. Check your connection and try again. | معرفناش ننزّل التسجيلات. اتأكد من النت وحاول تاني. |
| `exportFailed` | The file couldn't be made. Please try again. | معرفناش نعمل الملف. حاول تاني. |
| `exportOfflineNote` | You're offline: only the stories on this phone can be added. | إنت مش متصل بالنت: الحكايات اللي على الموبايل بس هي اللي هتتضاف. |
| `exportMobileTitle` | Use mobile data? | نستخدم باقة الموبايل؟ |
| `exportMobileBody` | About {size} of recordings will be downloaded on mobile data. | هننزّل حوالي {size} من التسجيلات على باقة الموبايل. |
| `exportMobileConfirm` | Download | نزّل |
| `exportEmpty` | No stories yet. Record one, then come back to download it. | لسه مفيش حكايات. سجّل حكاية وارجع نزّلها. |
| `exportReadmeIntro` | The stories of {family}, downloaded on {date}. | حكايات {family}، نزلت يوم {date}. |
| `exportReadmeContents` | The recordings are in the audio folder. Who told each story, and when, is in stories.json. | التسجيلات في فولدر audio. ومين حكى كل حكاية وإمتى مكتوب في stories.json. |
| `exportReadmeMissing` | These stories couldn't be added: | الحكايات دي معرفناش نضيفها: |
