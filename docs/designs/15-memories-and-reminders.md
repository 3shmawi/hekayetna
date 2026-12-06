# Spec 15 · Memories and gentle reminders (like Google Photos)

Status: ready for review (owner decisions D1–D2 have defaults) · ADR: [0002](../decisions/0002-local-first-and-fast-media.md)
PR title: `feat: memories on home and gentle reminders — on this day, birthdays, anniversaries`
Branch: `feat/15-memories` · Depends on: 12, 14 (09 for anniversaries) · Flag: `memories`

## Why

Google Photos brings a photo back on the right day, and it's the moment
people love the app. A family archive has even better moments: the day a
story was told a year ago, a grandmother's birthday, the anniversary of a
grandfather's passing, a story you never heard. Brought back gently, they
keep the family listening and recording, without likes, counts or streaks.

## Design references (`#artboard-R7Memories`, canvas in spec 11)

- **Memories row** on Home between the people rail and "New since your
  last visit": horizontal glass cards (148 × 188), each with a soft
  gradient, the kind ("A year ago today", "Sitto Fatma's birthday",
  "Remembering Giddu Ali", "You haven't heard this yet"), the narrator's
  avatar, the title (2 lines max) and a play button. Long press:
  **Hide this memory**, **Fewer like this**. The row is absent when there
  is nothing for today.
- **Notification** examples (lock screen, en/ar) and **Settings →
  Reminders**: master switch, one switch per kind, the time of day (default
  7:00 pm), **Show names in notifications** (D1).

## Code to read first

`lib/core/local_db/**` (spec 12), `lib/features/stories/**`,
`lib/features/family/data/models.dart` (persons),
`lib/features/prompts/**` (question of the week),
`docs/designs/09-remembrance.md`, `lib/features/settings/**`.

## Scope

### 1. Data

- Migration `00NN_person_dates.sql` (next free number): `persons.birth_date
  date` and `persons.death_date date` (the latter only if spec 09 hasn't
  added it), nullable, exact dates only; the free-text `approx_*` columns
  stay. pgTAP: same access as other person columns. Edit person gets both
  date pickers (optional, "only if you know the exact day").
- Local only: drift `memory_feedback` (memory key, hidden_at, fewer_kind).

### 2. Memory selection (`lib/features/memories/domain/memory_picker.dart`, pure Dart)

Input: today's local date, the local database (stories the user can hear,
persons, listening history), feedback. Output: up to 5 memories for today,
in this order:

| Kind | Rule |
|---|---|
| `anniversary` | a person with an exact `death_date` whose day falls within ±3 days (spec 09 window), and at least one story you can hear by or about them |
| `birthday` | a person with an exact `birth_date` today or in the next 2 days; living: a nudge to record ("Ask her about her childhood"); passed: their voice |
| `on_this_day` | stories created on this day 1, 2, 3… years ago that you can hear |
| `told_about_this_time` | a story whose `approx_year` is exactly 25, 50, 75… years ago this year (once a year per story) |
| `not_heard` | a family story you can hear, never played to the end, older than 30 days (at most one a week, newest first) |
| `question` | the question of the week (spec 07), on its day |

Feb 29 → Feb 28 in other years; the device's local date; a hidden memory
never comes back; "Fewer like this" halves that kind for 90 days. All of
it unit-tested with a fake clock.

### 3. Home row (`MemoriesRow`)

Per artboard. Tapping a card opens the story and plays it (birthday
nudge: opens Record with the narrator set to the person, topic
"childhood"). Accessibility: each card is one button with a label like
"A year ago today: The first Om Ali, told by Sitto Fatma. Play".

### 4. Local notifications (`lib/core/notifications/`)

- `flutter_local_notifications` (21.x on 2026-12-05; pin and date it) +
  `timezone` + `flutter_timezone`.
- **At most one notification a day**, at the chosen time, for the first
  memory of that day; anniversaries and birthdays win over the rest. Never
  between 10 pm and 8 am.
- Scheduled 14 days ahead every time the app opens or syncs (all previous
  ones cancelled first), Android `inexactAllowWhileIdle` (no exact-alarm
  permission), iOS `UNCalendarNotificationTrigger`.
- **Permission**: never at first launch. Asked once, with a pre-prompt
  sheet ("Hear your family on the days that matter?"), right after the
  user's first story is sent or the first time the memories row appears.
  Denied: the row still works; Settings explains how to turn it on.
- **Copy** (D1 default): "A family memory from a year ago" / "ذكرى من
  العيلة من سنة" with no names, unless **Show names in notifications** is
  on ("Hear Sitto Fatma's story from a year ago").
- Tapping opens the app on that memory (deep link
  `/memories/<kind>/<id>`, a hostile-input case in
  `test/security/deep_link_test.dart`).
- Sign-out cancels everything.

## Acceptance criteria

- **AC-1** Migration + pgTAP; date pickers in edit person.
- **AC-2** `memory_picker` unit tests: every kind, ordering, limits, leap
  years, hidden and "fewer like this".
- **AC-3** Memories row matches `R7Memories` (goldens light/dark × en/ar,
  long titles); absent when empty.
- **AC-4** Notification scheduling: one a day max, quiet hours, cancelled
  on sign-out and when switched off (unit tests with a fake scheduler).
- **AC-5** Permission flow: pre-prompt shown once at the right moment;
  denial keeps the row (widget tests).
- **AC-6** Tap on a notification opens the right story (integration test
  with a fake notification payload).
- **AC-7** Settings → Reminders matches the artboard.
- **AC-8** `docs/features/memories.md` (new) with copy for owner review;
  privacy policy: reminders are computed on the phone, nothing is sent.

## Analytics

`memory_shown` {kind}, `memory_opened` {kind, from: home|notification},
`memory_hidden` {kind}, `reminder_permission` {granted}. No names, titles
or dates.

## Owner decisions (defaults used until answered)

- **D1 Names on the lock screen**: off by default (privacy) · on.
- **D2 Reminder time**: 7:00 pm daily (default) · morning.
