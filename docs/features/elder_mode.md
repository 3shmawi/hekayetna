# Elder mode (spec 08)

Two big buttons and large text, set up by the family on the grandparent's own
phone. Spec: [designs/08-elder-mode.md](../designs/08-elder-mode.md). **The
copy below needs the owner's review before the flag is turned on in
production.**

## What it does
- **Settings → Elder mode** asks "Who is this phone for?" (living people of
  the tree; the person linked to this account is preselected).
- **Home** (`/easy`): the person's name, "{n} new family stories", **Tell a
  story** (with the question of the week) and **Listen to the family**.
- **Tell a story** (`/easy/record`): the question, the record button (tap to
  start, pause and go on) and **Done**. Then one question: **Keep it just for
  me** (first and highlighted) or **Share with the family**. The title is the
  question, else "A story from {date}". With `fast_send` on it goes through
  the send queue; else it is saved on the spot with a progress bar.
- **Listen** (`/easy/listen`): large cards, newest first, one tap plays or
  pauses. A story is "new" until played to the end.
- **Turn off:** press and hold the name for 2 seconds and confirm. Screen
  readers get the same as a custom action on the name.

## Rules
- Only the three `/easy` screens, sign-in, the new-password screen, the
  welcome screen and the update gate open while it is on
  (`lib/core/router/elder_redirect.dart`).
- Stored on this phone only: `elder_mode_person_id`,
  `elder_mode_set_by_name`. Cleared on sign-out or account deletion, and when
  the person is no longer in the family.
- "New" = not made by this account, not in the elder's own voice, and not
  heard yet (the listening table, plus a list on the phone).
- **Unfinished recordings:** elder mode never opens the continue screen. A
  take stays on the phone as a draft, and the normal app offers it after elder
  mode is off. Leaving the record screen with Back pauses the take; coming
  back shows it, to go on or finish. A take that failed to save can be tried
  again at once; after "Go back home" it waits as a draft.

## Flag
`elder_mode`: always on in dev and staging; production follows the remote
flag. Off = the app behaves as before, also on a phone where the mode was on
(the choice is kept, so turning the flag on again brings the mode back). In
production, a launch before the flag has been fetched counts as off.

## Code
- `lib/features/elder/`: `data/` (flag, heard list), `domain/` (rules),
  `presentation/` (listener, setup sheet, home, record, listen)
- `lib/core/ui/elder_ui.dart`: large scaffold, buttons, text scale
- `lib/core/router/elder_redirect.dart`

## Analytics
`elder_mode_enabled`, `elder_mode_disabled`, `elder_story_recorded`
{shared: bool}, `elder_listen_played`. No names or ids.

## Copy for owner review
Where Arabic depends on gender the order is female / male / unknown.

| Key | English | Arabic (Egyptian) |
|---|---|---|
| `settingsElderTitle` | Elder mode | الوضع السهل |
| `settingsElderHint` | Two big buttons, large text. For the grandparent's own phone. | زرارين كبار وخط كبير. لموبايل الجد أو الجدة. |
| `elderWho` | Who is this phone for? | الموبايل ده بتاع مين؟ |
| `elderTurnOn` | Turn on elder mode | شغّل الوضع السهل |
| `elderNoPeople` | Add this person to the family tree first, then turn elder mode on. | ضيف الشخص ده لشجرة العيلة الأول، وبعدين شغّل الوضع السهل. |
| `elderGreeting` | Hello, {name} | أهلًا يا {name} |
| `elderGreetingPlain` | Hello | أهلًا وسهلًا |
| `elderNewStories` | 1 new family story / {number} new family stories | حكاية جديدة من العيلة / حكايتين جداد من العيلة / {number} حكايات جديدة من العيلة / {number} حكاية جديدة من العيلة |
| `elderTell` | Tell a story | احكي حكاية |
| `elderListen` | Listen to the family | اسمعي العيلة / اسمع العيلة / حكايات العيلة |
| `elderOffHint` | To go back to the normal app, press and hold your name for 2 seconds. | عشان ترجعي للتطبيق العادي، دوسي على اسمك ثانيتين. / عشان ترجع للتطبيق العادي، دوس على اسمك ثانيتين. / للرجوع للتطبيق العادي: ضغطة على الاسم لمدة ثانيتين. |
| `elderOffAction` | Turn off elder mode | اقفل الوضع السهل |
| `elderOffTitle` | Turn off elder mode? | نقفل الوضع السهل؟ |
| `elderOffBody` | The app goes back to its normal screens. | التطبيق هيرجع لشاشاته العادية. |
| `elderOffSetBy` | {name} turned it on. | الوضع السهل اتشغّل بواسطة {name}. |
| `elderOffConfirm` | Turn it off | اقفله |
| `elderOffKeep` | Keep elder mode | خليه شغّال |
| `elderBack` | Back | رجوع |
| `elderRecordStart` | Tap the red circle to start. | دوسي على الدايرة الحمرا عشان تبدأي. / دوس على الدايرة الحمرا عشان تبدأ. / البداية من الدايرة الحمرا. |
| `elderRecording` | Recording. Tap the circle to pause. | بنسجّل. دوسي على الدايرة عشان توقفي شوية. / بنسجّل. دوس على الدايرة عشان توقف شوية. / بنسجّل. ضغطة على الدايرة توقّف شوية. |
| `elderPaused` | Paused. Tap the circle to go on. | واقفين شوية. دوسي على الدايرة عشان تكمّلي. / واقفين شوية. دوس على الدايرة عشان تكمّل. / واقفين شوية. ضغطة على الدايرة نكمّل. |
| `elderShareQuestion` | Share this story with the family? | تحبي العيلة تسمع الحكاية دي؟ / تحب العيلة تسمع الحكاية دي؟ / العيلة تسمع الحكاية دي؟ |
| `elderKeep` | Keep it just for me | خليها ليا أنا بس |
| `elderShare` | Share with the family | شاركيها مع العيلة / شاركها مع العيلة / مشاركة مع العيلة |
| `elderSaving` | Saving your story… | بنحفظ الحكاية… |
| `elderSaveFailed` | We couldn't save it yet. Your story is safe on this phone. | لسه ما اتحفظتش. الحكاية في أمان على الموبايل. |
| `elderTryAgain` | Try again | نحاول تاني |
| `elderGoHome` | Go back home | نرجع للأول |
| `elderThanks` | Thank you! The family will love this. | شكرًا! العيلة هتفرح بيها أوي. |
| `elderStoryFrom` | A story from {date} | حكاية من {date} |
| `elderListenTitle` | Family stories | حكايات العيلة |
| `elderNewBadge` | New | جديدة |
| `elderPlayFailed` | This one didn't play. Tap to try again. | ما اشتغلتش. ضغطة كمان ونحاول تاني. |
| `elderEmpty` | No stories yet. | لسه مفيش حكايات. |
| `elderLoading` | Loading… | لحظة… |
| `elderLoadFailed` | We couldn't open the stories. | ما عرفناش نفتح الحكايات. |
| `elderOffline` | No internet. Stories saved on this phone still play. | مفيش إنترنت. الحكايات المحفوظة على الموبايل هتشتغل. |

## Tests
`test/features/elder/`, `test/core/router/elder_redirect_test.dart`,
`test/security/deep_link_test.dart`, `test/app/launch_recovery_test.dart`,
`test/golden/elder_golden_test.dart`,
`integration_test/elder_mode_test.dart` (not yet run on a device or
simulator; its microphone and player are fakes).

## Demo & post
**Hook (first 2 seconds):** "An app Teta can use: two buttons."
**Scenario (what the integration test shows, with beat() pauses):**
1. In Settings, turn on elder mode for Sitto.
2. Tap "Tell a story", record, tap Done, keep it private.
3. Tap "Listen to the family" and play a story.
4. Press and hold the name to turn elder mode off.

The demo uses the sample family only, never a real person.
**Caption (English):** The best storytellers shouldn't need help with an app.
Elder mode: two big buttons, large text, and their stories stay theirs.
**Caption (Egyptian Arabic):** أحلى حكايات عند ناس مش بتحب التطبيقات
المعقدة. الوضع السهل: زرارين كبار وخط كبير، والحكاية بتاعتهم.
**Hashtags:** #flutter #buildinpublic #familystories
