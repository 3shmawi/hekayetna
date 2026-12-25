# Feature: push, "a new story was shared with you" (spec 17)

> **Not live.** No Firebase project or APNs key exists, and the app ships no
> push SDK: `NoPushClient` is used, so nothing is shown or sent. The owner
> steps are in [release.md](../release.md) → "Push notifications".
> Flag `push`: on in dev and staging, off in prod until turned on in PostHog.

## What it does (once set up)
- A story shared with you: one notification per story and person. The family
  owner is also told when someone joins.
- A tap syncs first, then opens the story (Home if you can't see it), or the
  Family tab for "joined". With the app open there is no system notification:
  a short message with **Open** appears instead.
- The permission question is the one from spec 15, asked once for both.
- **Settings → Reminders → New stories shared with me** (default on). Off
  removes this phone from the list, "joined" notices too.

## Privacy
The server sends the text, so it knows it. It never holds a story title, and a
name only when the phone turned on **Show names in notifications** (off by
default). The data part is `type` and, for a story, `story_id`. Google (FCM)
and Apple (APNs) deliver the message. What is stored: the phone's push token,
platform, language and the names switch (`push_tokens`), and which message was
already sent (`push_sent`: ids only).

## Copy (for the owner to review)
`{name}` is the person in the family tree linked to the sender (else their
profile name). Arabic verbs follow that person's gender; without one the last
form is used. The first and third rows are spec 17's text; the rest are new.

| When | English | Arabic |
|---|---|---|
| New story, names on, female | {name} shared a story with you | {name} شاركتك حكاية |
| New story, names on, male | {name} shared a story with you | {name} شاركك حكاية |
| New story, names off | A new family story was shared with you | حكاية عيلة جديدة اتشاركت معاك |
| New story, names on, gender unknown | {name} shared a story with you | حكاية جديدة من {name} |
| Joined, names on, female / male | {name} joined the family | {name} انضمت للعيلة / {name} انضم للعيلة |
| Joined, names on, gender unknown | {name} joined the family | عضو جديد في العيلة: {name} |
| Joined, names off | Someone new joined your family | حد جديد انضم لعيلتك |

In-app texts: the `push*` keys in `lib/l10n/`.

## Architecture
- `lib/core/push/push_client.dart`: the device's push service (interface and
  the inert default).
- `lib/features/push/`: `domain/` (strict payload parsing), `data/` (flag,
  `PushService`, token table calls), `presentation/` (listener, providers).
- `Auth.releaseDevice`: runs before the session ends.
- `supabase/migrations/0015_push_tokens.sql`,
  `supabase/functions/notify/`.

## Analytics events
| Event | When | Properties |
|---|---|---|
| `push_received` | a message arrives while the app is open | `type` |
| `push_opened` | a notification (or the in-app Open) is used | `type` |

Messages that arrive while the app is closed are not counted. No ids.

## Tests
- `test/features/push/`, `test/features/memories/reminders_page_test.dart`,
  `test/security/push_test.dart`
- `supabase/tests/push_tokens.test.sql`
- `deno test --no-remote supabase/functions/notify/` (CI `security` job)
- Goldens `push_reminders_*`; integration `integration_test/push_test.dart`
  (fake push service).

Not checked: anything on a device or with Firebase, APNs, a deployed
function or a real webhook.

## Decisions & edge cases
See [spec 17](../designs/17-push-new-stories.md) → Deviations.
- Offline sign-out: the token can't be removed then. The app remembers, and
  deletes it at the next start with a connection; until then that phone can
  still get the old account's notices (names only if it had them on).
- A phone that changes account moves its token to the new member.
- Supabase database webhooks are not retried: a message lost to an outage
  stays lost. The story still arrives at the next sync.
- A member with memories off is only asked for permission after sending a
  story; Settings → Reminders offers "Allow notifications" too, but that page
  exists only with the `memories` flag.
- In production the flag is read through PostHog, so members who did not
  allow usage data get the flag's default (off), like the other flags.

## Demo & post
**Hook (first 2 seconds):** "Sitto recorded something for you."
**Scenario:** the integration test: Home, the in-app message arrives, Open,
the story. (Post only once push is live on real phones.)
**Caption (EN):** "When Sitto shares a story, you'll know."
**Caption (Egyptian Arabic):** "أول ما ستو تشاركك حكاية، هتعرف."
**Hashtags:** #FamilyStories #Hekayetna #حكايتنا
