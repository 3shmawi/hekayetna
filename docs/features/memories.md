# Feature: memories and gentle reminders (spec 15)

> Flag `memories`: on in dev and staging, off in prod until turned on in PostHog.

## What it does
Home shows up to five memories for today, between the people rail and "New
since your last visit". A tap plays the story (or opens Record for a birthday
nudge or the week's question). Long press: **Hide this memory** or **Fewer
like this**. At most one local notification a day can bring a memory back.
**Settings → Reminders** has the master switch, one switch per kind, the time
(default 7:00 pm) and **Show names in notifications** (off by default).

## Privacy
Memories and reminders are **computed on the phone** from data it already has.
Nothing about them is sent anywhere: no push service, no server schedule. The
lock screen shows no names, titles or dates of birth unless the user turns
names on, and never a story title. The notification payload is a kind and an
id, nothing else.

## Rules
| Kind | When |
|---|---|
| `anniversary` | exact date of passing within ±3 days, with a story by or about them the member can hear |
| `birthday` | exact birth date today or in the next 2 days. Living: a nudge to record (never about yourself). Passed: their voice, only if there is one |
| `on_this_day` | a story recorded on this day 1, 2, 3… years ago (29 February → 28) |
| `told_about_this_time` | `approx_year` 25, 50, 75… years ago; once a year, on a day taken from the story id |
| `not_heard` | a family story by someone else, older than 30 days, never played to the end; one weekday per ISO week, newest first. Needs the listening history (`audio_cache`) |
| `question` | the question of the week, on Monday |

Order as above, at most 5, never two about the same story. "Fewer like this"
shows that kind every other day for 90 days. A hidden memory never returns.

**Reminders:** 14 days ahead, one a day, never between 10 pm and 8 am,
anniversaries and birthdays first; those two only on the day itself. Planned
again on open, resume, after sync and when settings or the language change.
All cancelled on sign-out (and account deletion), master switch off, flag off
and elder mode. Android uses inexact alarms (no exact-alarm permission), so a
reminder can arrive late.

**Permission:** asked once, after the first sent story or (from the second
launch) when the row first appears; never over another sheet. If denied, the
row still works and Settings → Reminders offers the system settings.
With push available ([push](push.md)) the same question covers both, and the
page gets a **New stories shared with me** switch.

## Architecture
- `lib/features/memories/`: `domain/` (picker, link parsing, feedback — pure),
  `data/` (flag, feedback store), `presentation/` (row, listener, pages).
- `lib/core/notifications/`: `Notifications` interface and plugin, pure
  `planReminders`, serialised `ReminderScheduler`.
- Hidden/fewer: drift table `memory_feedback` (schema 4), or
  SharedPreferences when there is no local database. Cleared at sign-out.
- Routes: `/memories/<kind>/<id>`, `/settings/reminders` ([deep links](../deep_links.md)).
- Demo mode never schedules or asks.

## Analytics events
| Event | When | Properties |
|---|---|---|
| `memory_shown` | a card appears | `kind` |
| `memory_opened` | a card or notification is opened | `kind`, `from` (home, notification) |
| `memory_hidden` | Hide this memory | `kind` |
| `reminder_permission` | the system question is answered | `granted` |

No names, titles or dates.

## Tests
- `test/features/memories/`, `test/core/notifications/`
- Routes: `test/security/deep_link_test.dart`; manifest: `platform_config_test.dart`
- Goldens: `test/golden/memories_golden_test.dart`
- Integration: `integration_test/memories_test.dart`

Not checked on a device or emulator: the Android and iOS builds, delivery of a
notification, the tap from a closed app, reboot rescheduling.

## Decisions & edge cases
See [spec 15](../designs/15-memories-and-reminders.md) → Deviations.

## Demo & post
**Hook (first 2 seconds):** "A year ago today, Sitto told this story."
**Scenario (what the integration test shows, with beat() pauses):**
1. Home shows a memory: a year ago today.
2. Tap it: the story opens and plays.
3. Settings → Reminders: choose whether names appear.

The demo uses the sample family only, never a real person.
**Caption (English):** Family stories come back on the right day. One gentle
reminder at most, worked out on your phone.
**Caption (Egyptian Arabic):** حكايات العيلة بترجعلك في يومها. تذكير هادي واحد
على الأكتر، وبيتحسب على موبايلك.
**Hashtags:** #flutter #buildinpublic #familystories

## Copy for owner review

| Key | English | Arabic |
|---|---|---|
| `memoryAnniversary` | Remembering {name} | بنفتكر {name} |
| `memoryBirthday` | {name}'s birthday | عيد ميلاد {name} |
| `memoryBirthdayPassed` | Remembering {name}'s birthday | في ذكرى ميلاد {name} |
| `memoryYearsToday` | {years, plural, =1{A year ago today} other{{count} years ago today}} | {years, plural, =1{من سنة زي النهارده} =2{من سنتين زي النهارده} few{من {count} سنين زي النهارده} other{من {count} سنة زي النهارده}} |
| `memoryAboutYears` | About {count} years ago | من حوالي {count} سنة |
| `memoryNotHeard` | You haven't heard this yet | لسه ماسمعتهاش |
| `memoryQuestion` | This week's question | سؤال الأسبوع |
| `memoryAskChildhood` | {gender, select, female{Ask her about her childhood} male{Ask him about his childhood} other{Ask about their childhood}} | {gender, select, female{اسألوها عن طفولتها} male{اسألوه عن طفولته} other{اسألوا عن أيام الطفولة}} |
| `memoryPlayLabel` | {kind}: {title}, told by {narrator}. Play | {kind}: {title}، بصوت {narrator}. تشغيل |
| `memoryPlayLabelNoNarrator` | {kind}: {title}. Play | {kind}: {title}. تشغيل |
| `memoryRecordLabel` | {kind}: {title}. Record | {kind}: {title}. تسجيل |
| `memoryHide` | Hide this memory | اخفي الذكرى دي |
| `memoryFewer` | Fewer like this | قلّل من النوع ده |
| `reminderAnniversary` | A family memory to remember today | ذكرى من العيلة النهارده |
| `reminderBirthday` | A family birthday today | النهارده فيه عيد ميلاد في العيلة |
| `reminderBirthdayPassed` | A family date to remember today | تاريخ نفتكره سوا النهارده |
| `reminderYearsAgo` | {years, plural, =1{A family memory from a year ago} other{A family memory from {count} years ago}} | {years, plural, =1{ذكرى من العيلة من سنة} =2{ذكرى من العيلة من سنتين} few{ذكرى من العيلة من {count} سنين} other{ذكرى من العيلة من {count} سنة}} |
| `reminderAbout` | A family story from about {count} years ago | حكاية من العيلة من حوالي {count} سنة |
| `reminderNotHeard` | There's a family story you haven't heard yet | فيه حكاية من العيلة لسه ماسمعتهاش |
| `reminderQuestion` | This week's family question is waiting | سؤال الأسبوع للعيلة مستنيك |
| `reminderAnniversaryNamed` | Remembering {name} today | النهارده بنفتكر {name} |
| `reminderBirthdayNamed` | It's {name}'s birthday today | النهارده عيد ميلاد {name} |
| `reminderBirthdayPassedNamed` | Hear {name}'s voice today | اسمع صوت {name} النهارده |
| `reminderYearsAgoNamed` | {years, plural, =1{Hear {name}'s story from a year ago} other{Hear {name}'s story from {count} years ago}} | {years, plural, =1{اسمع حكاية {name} من سنة} =2{اسمع حكاية {name} من سنتين} few{اسمع حكاية {name} من {count} سنين} other{اسمع حكاية {name} من {count} سنة}} |
| `reminderAboutNamed` | Hear {name}'s story from about {count} years ago | اسمع حكاية {name} من حوالي {count} سنة |
| `reminderNotHeardNamed` | You haven't heard {name}'s story yet | لسه ماسمعتش حكاية {name} |
| `reminderQuestionNamed` | A question to ask {name} this week | سؤال الأسبوع لـ {name} |
| `reminderChannel` | Family memories | ذكريات العيلة |
| `reminderChannelDescription` | At most one gentle reminder a day | تذكير هادي واحد في اليوم على الأكتر |
| `remindersTitle` | Reminders | التذكيرات |
| `remindersMaster` | Gentle reminders | تذكيرات هادية |
| `remindersMasterHelp` | At most one a day, worked out on this phone | واحد في اليوم على الأكتر، وبيتحسب على الموبايل ده |
| `remindersKinds` | What to remind me of | فكّرني بإيه |
| `remindersKindAnniversary` | Anniversaries of passing | ذكرى الرحيل |
| `remindersKindBirthday` | Birthdays | أعياد الميلاد |
| `remindersKindOnThisDay` | On this day | زي النهارده |
| `remindersKindTold` | Stories from years ago | حكايات من سنين |
| `remindersKindNotHeard` | Stories I haven't heard | حكايات لسه ماسمعتهاش |
| `remindersKindQuestion` | Question of the week | سؤال الأسبوع |
| `remindersTime` | Time of day | وقت التذكير |
| `remindersNames` | Show names in notifications | اعرض الأسامي في الإشعارات |
| `remindersNamesHelp` | Names can be read on a locked screen | الأسامي ممكن تتقري والموبايل مقفول |
| `remindersOffTitle` | Notifications are off | الإشعارات مقفولة |
| `remindersOffBody` | Allow notifications for this app to get reminders. The memories on Home work without them. | اسمح بالإشعارات للتطبيق علشان توصلك التذكيرات. الذكريات في الرئيسية شغالة من غيرها. |
| `remindersAllow` | Allow notifications | اسمح بالإشعارات |
| `reminderAskTitle` | Hear your family on the days that matter? | تحب تسمع عيلتك في الأيام المهمة؟ |
| `reminderAskBody` | At most one gentle reminder a day, worked out on your phone. You can change it any time in Settings. | تذكير هادي واحد في اليوم على الأكتر، بيتحسب على موبايلك. تقدر تغيّره في أي وقت من الإعدادات. |
| `reminderAskYes` | Remind me | فكّرني |
| `reminderAskNo` | Not now | مش دلوقتي |
