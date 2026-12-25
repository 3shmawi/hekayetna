# Remembrance (spec 09)

A calm page for family who passed, their voice one tap away, and a gentle
card around the anniversary. Spec:
[designs/09-remembrance.md](../designs/09-remembrance.md). **The copy below
needs the owner's review before the flag is turned on in production.**

## What it does
- **Edit person** gets "Birthday" and "Date of passing" (both optional, exact
  days only) and a switch for the Arabic prayer line. The free-text "about
  2019" field stays.
- **Remembered** = an exact or approximate date of passing. The person route
  then shows the remembrance page: portrait, name, years, "الله يرحمه" /
  "الله يرحمها" (Arabic only, gender known, switch on), stories in their own
  voice (3, then See all) and memories from the family.
- The **person sheet** shows the years and the line, with Play, Add a memory
  and See their page. The tree node looks like everyone else's.
- **Anniversary card**: on the page, and at the top of Home / the feed, from
  3 days before to 3 days after. It needs an exact date; Feb 29 counts as
  Feb 28 in common years; the phone's local date is used; there is no card in
  the first year. On the feed it shows only to members who can hear a story
  the person narrated.
- **Add a memory** opens `/record?about=<id>`: narrator = my own person (none
  if my account is not linked), the person in "people in this story", topic
  `life_events`. It can be removed before recording, is kept with the draft,
  and works with both the save screen and the send sheet.

## Flag
`remembrance`: always on in dev and staging; production follows the remote
flag (off until turned on). Off = the app behaves as before; dates another
phone saved are kept untouched.

## Code
- `lib/features/family/domain/remembrance.dart`: the rules (pure Dart)
- `lib/features/family/presentation/remembrance/`: page, view, card,
  providers, date fields
- `supabase/migrations/0013_person_dates.sql`

Dates are calendar days (`yyyy-MM-dd`), never shifted by time zone. Play
queues only stories the repository returned for this member, so row-level
security decides what can be heard.

## Analytics
`remembrance_opened`, `remembrance_played`, `memory_recorded`,
`anniversary_card_shown` (once per app session). No properties: no names,
ids or dates.

## Copy for owner review

| Key | English | Arabic (Egyptian) |
|---|---|---|
| Prayer line, man | (not shown) | الله يرحمه |
| Prayer line, woman | (not shown) | الله يرحمها |
| Card title, the day | Today, 5 years ago | النهارده، من ٥ سنين |
| Card title, ±3 days | This week, 5 years ago | الأسبوع ده، من ٥ سنين |
| Card, the day (man) | The family is listening to {name} today. Hear his voice, or add a memory of him. | العيلة بتسمع {name} النهارده. اسمع صوته، أو ضيف ذكرى عنه. |
| Card, the day (woman) | The family is listening to {name} today. Hear her voice, or add a memory of her. | العيلة بتسمع {name} النهارده. اسمع صوتها، أو ضيف ذكرى عنها. |
| Card, the day (unknown) | The family is listening to {name} today. Hear {name}'s voice, or add a memory. | العيلة بتسمع {name} النهارده. اسمع صوت {name}، أو ضيف ذكرى. |
| Card, the week (man) | The family is remembering {name}. Hear his voice, or add a memory of him. | العيلة فاكرة {name}. اسمع صوته، أو ضيف ذكرى عنه. |
| Card, the week (woman) | The family is remembering {name}. Hear her voice, or add a memory of her. | العيلة فاكرة {name}. اسمع صوتها، أو ضيف ذكرى عنها. |
| Card, no voice (man / woman) | The family is remembering {name}. Add a memory of him / her. | العيلة فاكرة {name}. ضيف ذكرى عنه / عنها. |
| Play | Play his voice / Play her voice / Hear {name}'s voice | اسمع صوته / اسمع صوتها / اسمع صوت {name} |
| Add | Add a memory | ضيف ذكرى |
| Own voice | In his own voice · 9 / In her own voice · 9 | بصوته · ٩ / بصوتها · ٩ |
| Memories | Memories from the family | ذكريات من العيلة |
| No memories | No memories from the family yet. | لسه مفيش ذكريات من العيلة. |
| Sheet link | See their page | افتح الصفحة |
| Page link | Photos and relationships | الصور وصلة القرابة |
| Record chip | A memory of {name} / Not about them | ذكرى عن {name} / من غير الذكرى |
| Date fields | Birthday / Date of passing / Optional, only if you know the exact day | تاريخ الميلاد / تاريخ الوفاة / اختياري، بس لو عارف اليوم بالظبط |
| Switch | Show the prayer line in Arabic | اعرض سطر الترحم |
| Error | The date of passing is before the birthday. | تاريخ الوفاة قبل تاريخ الميلاد. |

## Tests
`test/features/family/domain/remembrance_test.dart`, `data/person_dates_test.dart`,
`presentation/remembrance_*_test.dart`,
`test/features/recording/presentation/memory_record_test.dart`,
`test/security/deep_link_test.dart`,
`test/golden/remembrance_golden_test.dart`,
`integration_test/remembrance_test.dart` (not yet run on a device or
simulator), `supabase/tests/person_dates.test.sql`.

## Demo & post
**Hook (first 2 seconds):** "Giddu's voice, five years later."
**Scenario (what the integration test shows, with beat() pauses):**
1. Open the Family tree and tap Giddu.
2. See their page: the years and the anniversary card.
3. Tap "Play his voice".
4. Tap "Add a memory": Record opens as a memory of Giddu.

The demo uses the sample family only, never a real person.
**Caption (English):** Some voices should stay close. A quiet page for the
ones we miss: hear their stories, and add a memory of your own.
**Caption (Egyptian Arabic):** في أصوات لازم تفضل قريبة. صفحة هادية للي
وحشونا: اسمع حكاياتهم وضيف ذكرى من عندك.
**Hashtags:** #flutter #buildinpublic #familystories
