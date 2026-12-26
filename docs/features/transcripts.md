# Transcripts — the words of a story

> Keep this page current. Spec: [designs/10-transcripts.md](../designs/10-transcripts.md).

**Status (2026-12-25): built but inert.** No speech-to-text provider has been
chosen, contacted or wired. Cost per hour, data retention, training use and
Egyptian Arabic quality of any provider are **unknown**. No recording can leave
the project today.

## Three locks before any audio is sent
1. A provider adapter is in the deployed function **and** the function secrets
   and budget are set, **and** the single row of `transcription_service` says
   `available = true` with the same provider name.
2. The family owner turns **Show the words of each story** on in Settings
   (recorded: who, when, for which provider). A different provider later needs
   a new "yes".
3. The story is eligible: not opted out by its creator, its creator still a
   member, its audio in its own folder, and either saved after consent and
   shared (family, or chosen people) or asked for by its creator. An
   "only me" story, and any older story, is sent **only** when its creator asks.

The server checks these when it queues, claims, right before reading the audio
and right before saving the words.

## What it does (flag `transcripts`: on in dev/staging, off in prod)
- Story page: **Words** button when there are words or they are on the way.
- `/stories/<id>/words`: lines with times, the current line highlighted and
  kept in view (scrolling stops that; "Back to the current line" resumes), tap
  a line to play from it, search inside the story, mini player. Each line takes
  the direction of its own text. States: loading, waiting, failed (Try again
  for the creator), empty, none, error with retry. No translation tab (owner
  decision 3 is open; the `translation` column is unused).
- Story menu (creator): leave out / include / write out the words.
- Settings (family owner): the switch with consent text, and **Delete all
  written words**. The app learns whether a service exists from the RPC
  `transcription_settings` (`available`, `provider_name`); while it is false
  nothing about words shows in Settings (unless older words or an "on" switch
  remain, so they can be removed).
- Search: matches inside words are listed under **In the words**; a tap plays
  the story from there. If that call fails, search on the phone is unaffected.
- Elder mode shows none of this.
- Offline: words opened once are kept in the phone database (`cached_words`),
  removed when the story changes or disappears, on opt-out, sign-out and loss
  of the family. A transcript deleted on the server is noticed when the story
  is next synced or opened online.

## Turning it off and deleting
Turning the family switch off stops new ones; existing words stay readable.
**Delete all written words**, opting a story out, deleting a story or account,
and replacing a recording delete them. The provider's own copy follows the
provider's terms (unknown until one is chosen).

## Server
`0016_transcripts.sql`, `supabase/tests/transcripts.test.sql`, Edge Function
`supabase/functions/transcribe-story/` (tests: `logic_test.ts`, Deno with
fakes). It takes the header `x-transcribe-secret`, runs up to 3 stories a call,
retries with backoff up to 4 attempts, and logs only counts and error kinds.
The budget is in audio minutes per calendar month, booked before each call
(retries book again). The length is the larger of the app's duration and the
file size estimate. A story longer than the whole cap stays queued.

## Adding a provider
1. Write `supabase/functions/transcribe-story/<name>.ts` implementing
   `TranscriptionProvider` (`provider.ts`): take audio bytes, pass `signal` to
   `fetch`, return `{language, segments: [{startMs, endMs, text}]}`; never log.
   The factory reads its own secret from `env` and returns null without it.
2. Add one line to `providers` in `provider.ts`, with tests on a recorded,
   made-up fixture (never a real family recording).
3. Follow [release.md](../release.md) → "Transcripts".

## Analytics
`transcript_opened`, `transcript_line_tapped`, `transcript_search`
{`results_bucket`}, `transcription_enabled_changed` {`enabled`}. No words,
titles or ids.

## Copy for owner review
| Key | English | Arabic |
|---|---|---|
| `transcriptWords` | Words | الكلام |
| `transcriptTitle` | The words | كلام الحكاية |
| `transcriptNote` | These words were made automatically and may have mistakes. | الكلام ده اتكتب أوتوماتيك، وممكن يكون فيه أخطاء. |
| `transcriptWaiting` | Words will appear in a few minutes. | الكلام هيظهر بعد كام دقيقة. |
| `transcriptCheckAgain` | Check again | شوف تاني |
| `transcriptFailed` | We couldn't turn this story into words. | مقدرناش نكتب كلام الحكاية دي. |
| `transcriptEmpty` | No words were heard in this recording. | مسمعناش كلام في التسجيل ده. |
| `transcriptNone` | There are no words for this story. | مفيش كلام مكتوب للحكاية دي. |
| `transcriptSearch` | Search in this story | دوّر في الحكاية دي |
| `transcriptNoMatch` | No line has those words. | مفيش سطر فيه الكلام ده. |
| `transcriptBackToLine` | Back to the current line | ارجع للسطر الحالي |
| `transcriptPlayFrom` | Play from {time}: {text} | شغّل من {time}: {text} |
| `transcriptMenuRequest` | Write out the words | اكتب كلام الحكاية |
| `transcriptMenuLeaveOut` | Leave out of the words | ماتكتبوش كلامها |
| `transcriptMenuInclude` | Include in the words | اسمح بكتابة كلامها |
| `transcriptLeaveOutTitle` | Leave this story out? | تسيب الحكاية دي من غير كلام؟ |
| `transcriptLeaveOutBody` | Its written words are deleted and it won't be sent again. The recording stays. | الكلام المكتوب هيتمسح ومش هيتبعت تاني. التسجيل نفسه هيفضل. |
| `transcriptLeaveOutConfirm` | Leave it out | سيبها |
| `transcriptRequestTitle` | Write out the words? | نكتب كلام الحكاية؟ |
| `transcriptRequestBody` | This recording is sent to {service}, a transcription service outside the app, which writes down what is said. Everyone who can listen to the story can read the words. | التسجيل ده هيتبعت لـ{service}، خدمة كتابة برّه التطبيق، عشان تكتب اللي اتقال. وأي حد يقدر يسمع الحكاية يقدر يقرا الكلام. |
| `transcriptRequestConfirm` | Send it | ابعته |
| `transcriptRequested` | The words are on their way. | الكلام في الطريق. |
| `transcriptRequestRefused` | Words can't be made for this story right now. | مش هينفع نكتب كلام الحكاية دي دلوقتي. |
| `transcriptSettingsSwitch` | Show the words of each story | اعرض كلام كل حكاية |
| `transcriptSettingsSubtitle` | Recordings are sent to {service}, outside the app. | التسجيلات بتتبعت لـ{service}، برّه التطبيق. |
| `transcriptSettingsOff` | Recordings are not being sent anywhere for words. | مفيش تسجيلات بتتبعت لأي مكان عشان تتكتب. |
| `transcriptConsentTitle` | Send recordings to be written out? | نبعت التسجيلات عشان تتكتب؟ |
| `transcriptConsentBody` | To write down the words, recordings are sent to {service}, a transcription service outside the app. This covers new stories your family shares from now on. “Only me” stories and older stories are sent only if the person who recorded them asks, and they can leave any story out. You can turn this off at any time. | عشان الكلام يتكتب، التسجيلات بتتبعت لـ{service}، خدمة كتابة برّه التطبيق. ده للحكايات الجديدة اللي العيلة بتشاركها من دلوقتي. حكايات «أنا بس» والحكايات القديمة بتتبعت بس لو اللي سجّلها طلب، وهو يقدر يشيل أي حكاية. وتقدر توقّف ده في أي وقت. |
| `transcriptConsentConfirm` | Turn on | شغّل |
| `transcriptDeleteAll` | Delete all written words | امسح كل الكلام المكتوب |
| `transcriptDeleteAllTitle` | Delete all written words? | تمسح كل الكلام المكتوب؟ |
| `transcriptDeleteAllBody` | Deletes the written words of every story in your family. The recordings stay. | هيتمسح الكلام المكتوب لكل حكايات العيلة. التسجيلات هتفضل. |
| `transcriptDeleteAllConfirm` | Delete words | امسح الكلام |
| `transcriptDeleted` | Written words deleted | الكلام المكتوب اتمسح |
| `searchInWords` | In the words | في الكلام |

## Privacy policy and store forms (when a provider goes live)
`website/` and `store/` are not in this repository yet. When they are, or
wherever the policy is published, it needs (fill in the brackets):

> If your family owner turns on "Show the words of each story", recordings are
> sent to [provider], which turns them into text for us. [What it keeps, for how
> long, where, and whether it trains on it.] You can turn this off, leave any
> story out, or delete the written words at any time.

Arabic:

> لو صاحب العيلة شغّل «اعرض كلام كل حكاية»، التسجيلات بتتبعت لـ[الخدمة] عشان
> تكتبها لنا. [إيه اللي بتحتفظ بيه، لحد إمتى، وفين، وهل بتدرّب عليه.] وتقدر
> توقّف ده، أو تشيل أي حكاية، أو تمسح الكلام المكتوب في أي وقت.

`store/play_app_content.json` / App Store privacy: declare voice recordings and
their text as processed by a service provider, after re-reading Google's and
Apple's current definitions of "sharing".

## Testing
`test/features/transcripts/`, `test/golden/transcripts_golden_test.dart`,
`integration_test/transcripts_test.dart`, `test/security/deep_link_test.dart`.
Not yet run on a simulator or device, and never against a real provider.

## Demo & post
- **Hook:** "Grandma said it once. Now you can find it."
- **Scenario:** search "Shubra" → open the story from "In the words" → open the
  words → tap a line to hear it.
- **Caption (EN):** Search what was said, then hear it in their own voice.
- **Caption (Egyptian Arabic):** دوّر على الكلمة، واسمعها بصوتهم.
- **Hashtags:** #FamilyStories #حكايتنا #OralHistory
- Post only after it is live for everyone.
