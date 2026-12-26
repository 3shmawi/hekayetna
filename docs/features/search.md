# Search stories

> Keep this page current.

## What it does
The Search button in the feed header (before Settings) opens a full-screen
search over the stories the member can already see. It matches the title,
description, narrator names, names of people in the story and the topic
(in the app language). Results are story cards, like the feed, and play and
open the same way.

## User flows
1. Feed > Search button (`home_search_button`) > the field is focused.
2. Type; after 200 ms the results update. Empty query: a hint line
   ("Search by title, who's telling it, or topic"). No match: "No stories
   found" with the query. The clear button empties the field.
3. Tap a card to open the story (`/stories/<id>`), or its play button.

With the `transcripts` flag on and the family's words turned on, matches in
the words are added under "In the words" by a server call
([transcripts.md](transcripts.md)); the rest of search stays on the phone.

## Architecture
- Layers / main files: `lib/features/stories/` (it is part of the stories
  feature, not a new one):
  `data/story_search.dart` (`searchStories`, `normalizeForSearch`),
  `presentation/story_search_page.dart` (thin: debounce, providers,
  analytics), `presentation/story_search_view.dart` (pure view).
- State: the page reads `storyFeedProvider(StoryFilter())` (the same
  unfiltered list the feed chips use) and `personsProvider`. No new
  provider, no new request.
- Data sources: only the recent searches on the phone. Searching is on the device over the loaded list, so
  there is no backend, schema or RLS change; a member can only find what
  they can already see.
- Routes / deep links: `AppRoutes.search` = `/stories/search`, name
  `story_search`, on the root navigator (over the tab bar). Signed-in only
  (it is under `/stories`). Registered before `/stories/:id`. It takes no
  query parameters; any are ignored. See `docs/deep_links.md`.

## People, chips and recent searches (spec 16, flag `share_and_search`)
- Results are grouped: **People** (name only, same normalisation, by name)
  then **Stories** (order below). An empty group has no heading. Tapping a
  person opens `/family/people/<id>` with `go` (that route shows the
  remembrance page for someone who passed). Back then goes to the Family
  tab: pushing a tab page over this full-screen one crashes go_router.
- The topic and decade chips work with words or alone. People only match
  words.
- Recent searches: this phone only (`search.recent` in preferences), the
  last 8, one per spelling (`normalizeForSearch`), stored only when a result
  is opened, a recent is tapped or the keyboard's search key is pressed.
  Remove one, or **Clear**. Gone at sign-out and account deletion. Never in
  analytics or logs.
- Each name and topic is matched once per query, and the list is built
  lazily, so 2,000 stories stay fast.
- Flag off: no groups, people or recents.

## Matching rules
- Plain text, never a pattern: `.*`, `[(`, `<script>` are just characters.
- Case-insensitive, trimmed, spaces collapsed; invisible direction marks
  and zero-width characters are dropped.
- Arabic is normalized on both sides: no tashkeel or tatweel;
  أ إ آ become ا, ى becomes ي, ة becomes ه ("اسماء" finds "أسماء").
- Empty or whitespace-only query: no results (never everything).
- The query is cut at 100 characters (also the field's limit).
- Order: title matches first, then the rest; newest first in each group.

## Analytics events
| Event | When | Properties |
|---|---|---|
| `stories_searched` | once per settled (debounced) non-empty query, when results are known | `result_count`, `query_length`. Never the query text. |
| `story_opened` | a result is opened | none |

## Feature flags
`share_and_search` (on in dev and staging, off in prod until turned on in
PostHog): the section above.

## Tests
- Spec 16: `story_search_scale_test.dart`, `story_search_grouped_test.dart`,
  `share_search_stores_test.dart`, `share_search_flow_test.dart`, goldens in
  `share_search_golden_test.dart`, `integration_test/share_search_test.dart`.
- Unit: `test/features/stories/data/story_search_test.dart` (matching,
  Arabic, ranking, hostile input).
- Widget: `test/features/stories/presentation/story_search_test.dart` (every
  state with `expectAccessible`, typing, clearing, opening a result),
  `story_feed_view_test.dart` (the header button).
- Security: `test/security/deep_link_test.dart` (signed-out redirect,
  crafted query strings).
- Goldens: `search` and `search_empty` in `test/golden/golden_test.dart`;
  real-font iOS and Android shots in `test/screenshot/search_shots_test.dart`.
- Integration: `integration_test/search_test.dart`.

## Decisions & edge cases
- Client-side only: the feed is small (a family's stories) and already
  loaded; searching on the server would need a schema change and new RLS.
  Revisit if the list becomes paginated.
- There is no search artboard. The screen follows the Design System: the
  pushed `.top` header, the 56 px field of `WhoCanListen`, and the feed's
  cards.
- The helper text and the empty state are separate: the helper says what you
  can search, "No stories found" echoes a shortened query (40 characters).

## Demo & post
**Hook (first 2 seconds):** "Where was that story about Sitto's Om Ali?"
**Scenario (what the integration test shows, with beat() pauses):**
1. Open the feed, tap Search.
2. Type a word that matches nothing: "No stories found".
3. Clear it, type "sitto": the story appears.
4. Open the story.
**Caption (English):** Family stories get long. Now you can find any of them
in a second: search by title, who is telling it, or topic.
**Caption (Egyptian Arabic):** الحكايات كترت؟ دلوقتي دوّر بالعنوان أو باسم
اللي بيحكي أو بالموضوع، وهتلاقي أي حكاية في ثانية.
**Hashtags:** #flutter #buildinpublic #familystories
