# Spec 11 · Home v2: the approved redesign

Status: design approved by the owner (rounds 1–6, 2026-12-04/05) · spec ready for review
PR title: `feat: new home — glass story cards, people rail, quick menu and a calmer type scale`
Branch: `feat/11-home-v2` · Depends on: 01–07 (merged) · Flag: `home_v2` (on everywhere since 2026-12-28; false in PostHog switches it off)

## Why

Home is what every family member opens. The owner asked for a home that is
easy, modern and uses its space better, with smaller text, a Ruqaa touch in
Arabic, glass, motion, and quick actions like iOS. The design went through
six review rounds and is approved.

## Design references

Canvas: **Hekayetna · Home screen redesign**
<https://claude.ai/artifact/EpHi5JvSewHs3UH2aZjibY>. Every board has four
phones (light/dark × English/Arabic) and is interactive: press **Play → Play
on canvas** on the board's top bar, then tap.

| Board | What it shows |
|---|---|
| `#artboard-R4Home` | Home with content: a story playing, a card expanded, the long-press preview (light Arabic) |
| `#artboard-R4Long` | Long names, long titles, nine people in one story; the preview of the nine-person story (dark English) |
| `#artboard-R4NewFamily` | A new family with no stories: the empty state and the pulsing "add family" button |
| `#artboard-Motion` | Every animation, looping, with the motion table (durations, curves, Reduce Motion) |
| `#artboard-Fonts` | The font study; IBM Plex is the chosen pair |
| Components `Card`, `Home4` | The story card and Home with every prop (open them full window to inspect sizes) |

States that the boards don't draw (loading, error, offline) follow the Design
System's state views, restyled with the tokens below; spec 12 (offline) and
spec 13 (sending) add card states drawn on `#artboard-R7Sending`.

## Code to read first

`lib/features/stories/presentation/story_feed_page.dart`, `story_feed_view.dart`,
`feed_filters.dart`, `mini_player.dart`, `story_providers.dart`,
`lib/core/ui/story_card.dart`, `app_tab_bar.dart`, `wave_bars.dart`,
`play_pause_icon.dart`, `person_avatar.dart`, `skeleton_card.dart`,
`app_ui.dart` (glass and lite mode), `lib/core/theme/*`,
`lib/features/prompts/presentation/weekly_prompt_card.dart`,
`lib/features/family/presentation/invite_page.dart`, `docs/design.md`.

## Scope

### 1. Tokens (theme files first)

**Colours** (`AppColors`, `HekayetnaColors`; the "modern" palette of the
canvas):

| Role | Light | Dark |
|---|---|---|
| background (`sand`) | `#F4F3EF` | `#0F0F0E` |
| surface | `#FFFFFF` | `#1A1A18` |
| line | `#E3E0D8` | `#2E2D2A` |
| ink | `#161513` | `#F2F1EC` |
| ink soft | `#5E615C` | `#A9ADA6` |
| olive (primary) | `#2F6150` | `#8DC2AB` |
| on olive | `#FFFFFF` | `#0F241B` |
| olive tint | `#E4EEE8` | `#1E2E27` |
| terracotta (record) | `#9C4A21` | `#E58A5A` |
| on terracotta | `#FFFFFF` | `#2A1408` |
| terracotta tint | `#F3E1D6` | `#3A2418` |

Every text pair passes WCAG AA; the check script is in the canvas
(`Tokens` board) and must be repeated as a unit test on the Dart values.

**Glass** (new `AppGlass` in `app_ui.dart`, with the lite branch):
card fill white 62 % / `#262623` 55 %, blur 22, saturation 170 %, 1 px
border white 75 % / white 9 %; tab bar fill white 66 % / `#262623` 60 %,
blur 24. Background: the brand gradient of `Home4` (three radial gradients
of olive and terracotta over `sand`). Lite mode: solid `surface` cards with
the 1 px `line` border and no blur.

**Type** (`AppTextStyles`): body family **IBM Plex Sans** + **IBM Plex Sans
Arabic** (replaces Inter + Cairo app-wide; `fetch_fonts.py`, then update
`AppFonts`). Display family for the app name and section titles only:
**Fraunces** (English) and **Aref Ruqaa** (Arabic). Scale used on Home:

| Use | Size / weight | Line height en · ar |
|---|---|---|
| App name | 20 / 700, display font | 26 · 36 |
| Section title | 18 / 700, display font | 24 · 34 |
| Story title | 16 / 600 | 22 · 26 |
| Narrator name | 14 / 600 | 18 · 22 |
| Time on the voice strip | 14 / 600, tabular figures | 20 · 20 |
| Subtitle, people line, rail names, tab labels, "New" chip | 12 / 500–600 | 16 · 18 |

12 is the floor (owner decision, 2026-12-04; replaces the Design System's
15 for these secondary lines). All sizes scale with the system text size;
at 200 % nothing clips (lines grow, rows wrap where the board allows).
Arabic uses Arabic-Indic digits (`٣:٤٠`), English Latin digits.

**Motion** (`AppMotion`, values from `#artboard-Motion`): card enter 420 ms
ease-out, 12 px up, 70 ms stagger, first 6 cards only; play↔pause 200 ms;
playhead bars 700 ms loop; expand/collapse 280 ms (arrow-free, see 3);
record breathing 3.2 s loop; new-family pulse 2 s loop; skeleton shimmer
1.4 s; "New" chip pop 320 ms with 8 % overshoot; preview lift 360 ms;
menu 260 ms from the card's top start corner. Reduce Motion: fades or
nothing, as the table says.

### 2. Home layout (`HomePage` → `HomeView`, replaces the feed's view)

Top to bottom, 16 px side padding, 18 px between blocks:

1. **Header**: app icon (44, radius 12; the light or dark icon), then
   "Hekayetna" / "حكايتنا" with the family name under it (12, ink soft,
   one line). At the end a 48 px **Add family members** button with the new
   family-plus icon (add it to `AdaptiveIcons`). For a family with only one
   member it is filled olive with two soft rings leaving it every 2 s until
   someone joins; otherwise outlined. It opens the invite page.
2. **Search field**: 44 px glass pill, search icon and hint "Search
   stories, people, topics". Tapping opens the existing search page (the
   topic and decade chips of the old filter row move there, under the
   field).
3. **People rail**: "All" first (the waveform icon, selected by default),
   then every person who narrated a story, most recent first. 52 px
   circles with initials (photos when spec 05 avatars exist), name 12 px on
   **one line** with ellipsis. An olive ring means "has stories you haven't
   heard". Selecting a person filters the lists below to their stories.
4. **New since your last visit** (section title) with "3 new" at the end
   (olive, 14/600). Shows stories created after the last time Home was
   left; then the **question of the week** card (spec 07, glass); then
   **Earlier**. When nothing is new, only "Stories" with all of them.
5. **Tab bar**: a floating glass capsule (16 from the sides, 22 from the
   bottom plus the safe area, 68 tall, radius 34) with **Stories**,
   **Family**, **Settings** (24 px icon + 12 px label; the selected tab has
   an olive-tint pill). At the end, outside the capsule, the round
   terracotta **Record** button (68 px, mic icon only, breathing ring;
   accessibility label "Record a story"). The list scrolls under both.

### 3. Story card (`StoryCard` v2 in `lib/core/ui/`)

Glass, radius 20, padding 12 × 14, 10 px gaps:

- **Top row**: narrator avatar (36 px; olive ring when new) with the
  **"New" chip on its bottom edge** (18 px, olive, 12 px text, pops in);
  narrator name (14/600, one line, ellipsis); under it "Today · Ramadan"
  (when · topic, 12 px, one line); at the end the **⋯ button** (48 px
  target, 20 px icon).
- **Title**: 16/600, **one line**. When it is cut (or the narrator line
  or the people line is), the title is a button: tapping it opens the card
  to the full title and the people as name chips, tapping again closes it
  (280 ms; `Semantics(expanded:)`). No arrow icon.
- **Voice strip**: 48 px pill; the 40 px olive play/pause button (the
  SF-style filled play and rounded pause, never mirrored); 30 waveform bars
  (played part olive, the rest 35 %); the three bars at the playhead move
  while playing; the time ("12:04", or "4:51 / 12:04" while playing). The
  strip is laid out left-to-right in both languages, like every media
  control.
- **People line**: up to three overlapping 22 px circles, then "+N", then
  "With Sitto Fatma and 2 others" (12 px, one line). Tapping it opens the
  card like the title. Open: "In this story:" and a chip per person
  (circle + full name).
- **Long press** (and ⋯) opens the **preview**: the screen blurs and dims
  (scrim black 18 % light / 45 % dark, blur 18), the card lifts with its
  full details (narrator, "Today · Ramadan · 12:04", full title, every
  person as a chip), and a glass menu appears under it, aligned to the
  start edge: **Play**, **Open story**, and for the story's creator **Who
  can listen** and **Share with family**. Tap outside to close. Haptic:
  medium on long press. VoiceOver/TalkBack reach the same actions through
  ⋯ and as custom actions on the card.

### 4. States

- **Loading**: three skeleton cards with the shimmer, rail placeholders.
- **Empty, new family** (`#artboard-R4NewFamily`): the three steps, "Not
  sure what to ask? See questions", the pulsing invite button.
- **Error**: `ErrorView` with Retry in the list area; header, search and
  tab bar stay.
- **Offline**: the global banner; until spec 12 the existing behaviour.
- **Long content** (`#artboard-R4Long`): every rule above (one-line names
  and titles, "+N", chips wrap when opened).

### 5. Playing

Tapping play on a card plays inline (the strip shows progress). The mini
player appears only when the playing story's card scrolls out of view or
another tab is open; it sits above the floating tab bar as a glass capsule
of the same width. One story plays at a time.

## Acceptance criteria

- **AC-1** Tokens: colours, glass, type, motion in the theme files; a unit
  test checks AA contrast of every text pair in both themes.
- **AC-2** Fonts swapped app-wide to IBM Plex (licenses registered); the
  display font is used only for the app name and section titles.
- **AC-3** Home matches `R4Home`, `R4Long`, `R4NewFamily` in light/dark ×
  en/ar; goldens for content, long, empty, loading, error.
- **AC-4** Card: one-line narrator and title; tapping a cut title or the
  people line opens and closes the card; uncut titles aren't buttons
  (widget tests, both languages).
- **AC-5** Long press and ⋯ open the preview with the right menu for the
  creator and for others; outside tap closes it; semantics custom actions
  exist (widget tests).
- **AC-6** New since last visit: the last-visit time is stored locally when
  Home is left; the count, the chip and the rail rings follow it (unit test
  with a fake clock).
- **AC-7** Tab bar: three tabs + Record; Record opens the record screen;
  44/48 targets; `expectAccessible()` on Home.
- **AC-8** Reduce Motion: no loops, fades only (widget test with
  `disableAnimations`).
- **AC-9** 200 % text: no clipping on a 320-wide phone (golden).
- **AC-10** Integration test (demo style): open Home, filter by Sitto in the
  rail, open a long title, long-press a card, Play from the menu, open the
  story, back.
- **AC-11** `docs/features/stories.md` and `docs/design.md` updated
  (tokens table, fonts); the Design System artifact gets the new tokens in a
  follow-up the owner reviews.

## Analytics

`home_viewed` {has_new: bool}, `home_person_filtered`, `story_card_expanded`,
`story_preview_opened` {via: long_press|more_button},
`story_menu_action` {action: play|open|who_can_listen|share_family},
`story_played` {from: home}. No names, titles or ids of people.

## Out of scope

Sending states on the card (spec 13), offline badges (spec 14), memories
row (spec 15), delete from the menu (owner decision pending: it needs a red
"danger" colour the Design System doesn't have yet).

## Questions (with defaults)

- **"3 new" is a count**, and `docs/features/ux-design.md` says "no counts".
  Resolved: kept as drawn (the owner approved it); `ux-design.md` now allows
  this one quiet count and still bans badges on icons and tabs.
- **Mini player on Home** isn't drawn. Default: section 5.
