# Stories and player (spec 03)

## Layers
- Data: `StoryRepository`, `FamilyRepository`, `PhotoRepository` return
  `Future<Result<T>>` through `guard`. Implementations keep private raw
  methods and public guarded wrappers. Old callers use `.unwrap()` until
  their screens are rewritten (see `result.dart`).
- Errors: `FamilyFailure` (invalid invite code, member removed, not owner,
  cannot remove self, membership not found), mapped in `backend_errors.dart`.
- State: `story_providers.dart` (`currentSpaceProvider`,
  `storyFeedProvider(StoryFilter)`, `storyProvider(id)`, `personsProvider`,
  `membersProvider`, `storyActionsProvider`).
- Player: `player/audio_engine.dart` (fakeable just_audio wrapper) and
  `audio_player_controller.dart`. Refreshes the signed URL after 14 minutes
  or on a playback error. Speeds 0.75 to 1.5. Stops when the user changes.
- UI: pages read providers and pass plain values to views
  (`StoryFeedPage` to `StoryFeedView`, `StoryPage` to `StoryView`).
  `MiniPlayer` sits above the tab bar in `HomeShell` while a story plays and
  its page is not open.

## Analytics events (no titles, names or ids are sent)
`story_feed_filtered`, `story_opened`, `story_played`,
`story_speed_changed`, `story_skipped` {direction}, `story_deleted`,
`story_edited`,
`stories_searched` (counts only).

## Known gaps
Search is built ([search.md](search.md)). Person-chip tap (spec 05), "selected people" visibility (spec 04),
dedicated goldens, and the demo integration test. See the PR checklist.

## The story page (spec 22a)
[Spec](../designs/22-listen.md), design board "2 · Listen". `StoryPage` wires
state, `StoryView` draws it, `lib/core/ui/story_player.dart` is the player.

- Home's gradient, the shared header (back, ⋯), no bottom bar.
- The narrator's initial (no photo yet), the title, one line "Told by ·
  date · topic", then "Recorded by" / "Waiting to send" and the sending line.
- The waveform (drag to seek; a slider labelled "Position" whose value reads
  "1 minute 12 seconds of 2 minutes 34 seconds"; mirrors in RTL), the time,
  then speed, back 15, play, forward 15 and keep on this phone. The row reads
  left to right in Arabic too.
- **Skip** (`AudioPlayerController.skip`): from the engine's position (quick
  taps add up), stops at the start and 1 s before the end so it never starts
  a queue's next story. Playing stays playing, paused stays paused; after the
  end, going back waits paused. Disabled until the player has this story.
- **Keep** follows the card menu: hidden while stories aren't kept and for
  recordings made on this phone; kept through a person or "keep everything"
  shows on but can't be changed here.
- "Continue from 3:10", then **Who can listen** ("Only me", "3 people" /
  "Selected people", "The whole family"; only the creator can change it, and
  only the creator is told names or a count, because row-level security shows
  others just their own grant) and **The words** when there are any. The full
  visibility sentence is below the group.
- In this story, the description, photos. ⋯ keeps edit, who can listen, the
  words choices and delete, or report for others.
- Loading is a shimmer in the page's shape (`SkeletonKind.storyPage`).

A story with no stored waveform draws a steady pattern from its id
(`pseudoWaveform`), never a plain bar.

**Analytics**: `story_skipped` {direction: back|forward}. Keep sends the card
menu's `story_menu_action` {action: keep/remove}.

**Tests**: `test/features/stories/presentation/story_view_test.dart`,
`story_page_test.dart`, `test/features/stories/player/`, goldens `story_*`
and `story_listener_*`, `integration_test/stories_test.dart`.

## Home v2 (spec 11)
On for everyone since 2026-12-28. `home_v2` in PostHog is now a kill switch:
set it to false to bring back the old feed (it reaches only people who
allowed usage data; everyone else keeps the new Home). Code:
`lib/features/stories/presentation/home/` (`HomePage` wires state,
`HomeView` takes data and callbacks), shared widgets in `lib/core/ui/`
(`HomeStoryCard`, `VoiceStrip`, `PeopleLine`, `AppFloatingTabBar`,
`CardEnter`).

**Layout**: header (app icon, name, family name, add-family button that
pulses while the family has one member), search pill (opens the search page,
which now holds the topic and decade chips), people rail (All + narrators,
olive ring = unheard new stories), "New since your last visit" with a quiet
"N new", the question of the week, "Earlier" (or just "Stories" when nothing
is new), and the floating glass tab bar with Stories, Family, Settings (all three
are tabs) and the Record button. The mini player is a full-width glass
capsule above the bar and shows only when the playing card is off screen or
another tab is open; on the Record tab only while something is playing.

**Card**: one-line narrator and title; a cut title or people line is a
button that opens the card (full title, a chip per person); long press or
the three-dot button opens the preview with Play, Open story and, for the
creator, Who can listen and Share with family. Custom semantics actions
mirror the menu.

**Audience icon (spec 16, flag `share_and_search`)**: after the time, on the
member's own cards only: lock ("Only you can hear this"), two people
("Chosen people can hear this"), house ("The whole family can hear this").
The label is part of the card's spoken label. The preview also offers
**Invite someone to hear this**, and a "joined, share?" card can sit under
the header ([invite.md](invite.md)).

**First open**: `HomeLoadingView` (a shimmer in Home's shape) while the
family is being read, never a spinner. After the first sync Home opens from
the phone's database and changes only what the background sync changed.

**Playback progress**: the wave follows `PlayerState.progress` (the player's
real position and duration), never whole seconds, so a short story fills it
to the end.

**States**: loading (skeleton cards and rail), empty new family (three
steps), error (`ErrorView` with Retry; header and bar stay), long content
(goldens at 375 and 320 wide with 200 % text), Reduce Motion (no loops).

**Last-visit rule**: `LastVisitStore` keeps `home_last_visit_ms` in shared
preferences. It is written when Home is left (tab change, route change,
app paused) and read on return; stories created after it are "new". The
first visit has no value, so nothing is marked new. Storage errors count as
a first visit.

**Analytics**: `home_viewed` {has_new}, `home_person_filtered`,
`story_card_expanded`, `story_preview_opened` {via}, `story_menu_action`
{action}, `story_played` {from: home}. No names, titles or person ids.

**Decisions & edge cases**: see [the approved spec](../designs/11-home-v2.md).
The app icon is bundled as `assets/branding/icon.png`. Delete from the menu
and sending or offline card states are out of scope (specs 12-14).

**Demo & post**
- Hook: "One tap on Sitto and her stories are right there."
- Scenario: open Home, tap Sitto in the rail, open a long title, long-press
  a card, Play from the menu, open the story, go back
  (`integration_test/home_test.dart`).
- Caption (EN): A calmer Home for family stories: glass cards, a people
  rail, and a quick menu on long press.
- Caption (AR, Egyptian): الشاشة الرئيسية الجديدة لحكايتنا: كروت زجاجية، شريط للعيلة، وقايمة سريعة لما تدوس ضغطة طويلة.
- Hashtags: #Hekayetna #FamilyStories #Flutter #BuildInPublic

## Listen anywhere (spec 14)
Behind the `audio_cache` flag (needs `local_first`; both on for everyone,
a remote `false` in PostHog switches them off).
Flag off: nothing below shows or happens.

- Playing a story that isn't on the phone streams it and downloads it at the
  same time (any connection). The next play is from the phone.
- New and kept stories download by themselves: newest first, two at a time,
  up to 100 MB per run, following **Download automatically** and never past
  the storage limit (kept ones are not held by the limit).
- Above the limit the least recently played downloads are removed. Own
  recordings and kept stories never are.
- A card shows an icon when its audio is on the phone. The preview offers
  **Keep on this phone** / **Remove from this phone**; a person has **Keep
  their stories on this phone**; Home's rail ends with an **On this phone**
  chip; Settings has **Storage** (see [settings.md](settings.md)).
- The story page offers **Continue from 4:51** when the last listen stopped
  after 5 s and more than 30 s before the end. The position is saved at
  pause, stop, story change, every 10 s and when the app is left.
- Not built: lock-screen controls and background playback (spec "Deviations").

Code: `lib/core/media/` (`audio_library.dart`, `download_plan.dart`,
`eviction_plan.dart`, `audio_downloader.dart`), `lib/app/audio_providers.dart`.

**Analytics**: `audio_cached` {source: played/auto, bytes_bucket},
`audio_cache_evicted` {count_bucket}, `audio_pinned` {scope},
`story_played` {from: home/story/person/other, local}. With the flag on the
player is the only sender of `story_played`. No names, titles or ids.

**Tests**: `test/core/media/`, `test/features/stories/player/audio_player_offline_test.dart`,
`test/features/stories/presentation/offline_ui_test.dart`,
`test/features/settings/presentation/storage_screen_test.dart`,
`test/golden/offline_golden_test.dart`, `integration_test/offline_test.dart`.

**Demo & post (spec 14)**
- Hook: "Sitto's stories, even with no internet."
- Scenario: play a story, see it stay on the phone, keep it, filter "On this
  phone", open Storage (`integration_test/offline_test.dart`).
- Caption (EN): Press play once and the story stays with you, online or not.
- Caption (AR, Egyptian): شغّل الحكاية مرة وهتفضل معاك، بالنت أو من غيره.
- Hashtags: #Hekayetna #FamilyStories #Flutter #BuildInPublic
