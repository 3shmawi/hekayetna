# Design

The UI is designed first in Claude (Design System + Design artifacts), then
built to match. Code never invents its own look.

| Source | Link |
|---|---|
| Design System (tokens, components, guidelines) | [Hekayetna Design System](https://claude.ai/artifact/3DTUAPe6vLSCwpSGRNhCv1) |
| Screens (Design canvas) | [Hekayetna App Screens](https://claude.ai/artifact/B5gEE7QpXmeEE4EPiUDuw1): feed, story, recording, who can listen, family, welcome; Arabic + dark |
| **Home redesign and plan v2 screens** (Design canvas, approved round 6, 2026-12-05) | [Hekayetna · Home screen redesign](https://claude.ai/artifact/EpHi5JvSewHs3UH2aZjibY): Home (`R4Home`, `R4Long`, `R4NewFamily`), `Motion`, `Fonts`, components `Card` and `Home4`; v2 boards `R7Sending`, `R7Offline`, `R7Memories`, `R7Join` for specs 13–16. **Where it differs from the Design System, this canvas wins** (tokens in `designs/11-home-v2.md`). |
| **Missing screens** (Design canvas, approved 2026-12-30) | [canvas](https://claude.ai/artifact/AFan5RSkFLDzmPjibwXrfU): board "3 · Family map" (map, someone selected, nobody added yet; light and dark), built by spec [20](designs/20-family-map-v2.md). For the screens it covers, this canvas wins. |
| App icon | [docs/brand/app_icon.md](brand/app_icon.md) · [review page](https://claude.ai/artifact/XHwNGDtYoB33cfYjAEkQC8): concept, construction, variants, previews; source `tool/brand/build_icons.py` |
| Store screenshots | <!-- claude.ai/artifact/… --> |

## Tokens → code
| Design System token | Code |
|---|---|
| Colors (light + dark) | `lib/core/theme/app_colors.dart` → `AppColors` (light values) + `HekayetnaColors.dark` → `AppTheme.light/dark` (`ColorScheme` roles + the `HekayetnaColors` theme extension: `record`, `onRecord`, `recordTint`, `gold`, `goldTint`, `line`, `inkSoft`, `sand`) |
| Type scale, font family | `lib/core/theme/app_text_styles.dart` (`AppTextStyles`), fonts in `lib/core/theme/app_fonts.dart` (`AppFonts.latin` / `AppFonts.arabic`) |
| Spacing, radius, sizes | `lib/core/theme/app_dimens.dart` (`AppDimens`, 375×812 design size) |
| Components (buttons, cards, chips, player, record, visibility, tab bar…) | `lib/core/ui/` exported from `app_ui.dart`: `AppButton`, `AppChip`, `PersonAvatar`, `StoryCard`, `StoryPlayer` (story page), `AudioPlayerCard`, `WaveScrubber`, `RecordButton`, `VisibilityPicker`, `AppSectionLabel`, `SkeletonCard`, `EmptyView`, `AppTabBar` |
| Icons (Material/Cupertino) | `lib/core/adaptive/adaptive.dart` → `AdaptiveIcons`; feature code never touches `Icons.` directly |

When the Design System changes, update these files first, then screens.

### Plan v2 look (from spec 11 on)

Spec 11 brings the approved Home redesign's tokens into these files, and
every later screen uses them:
- **Colours**: the "modern" palette (warm off-white `sand` #F4F3EF, olive
  #2F6150, terracotta #9C4A21 for record; dark #0F0F0E / #8DC2AB / #E58A5A).
  Full table in `designs/11-home-v2.md` → "Tokens".
- **Glass** (`AppGlass` in `app_ui.dart`): cards fill white 62 % / #262623
  55 %, blur 22; tab bar 66 % / 60 %, blur 24; 1 px light border; lite mode
  draws solid `surface` with the `line` border.
- **Type**: IBM Plex Sans + IBM Plex Sans Arabic for everything; Fraunces
  (English) and Aref Ruqaa (Arabic) only for the app name, section titles,
  the Family tab's title and the name in its person sheet. **12 px is the smallest text** (owner decision 2026-12-04); story
  titles 16, names 14.
- **Navigation**: a floating glass capsule tab bar (Stories · Family ·
  Settings) with a round terracotta Record button beside it at the end edge.
  Settings is a real tab; its sub-pages keep the bar, with a back button.
  The mini player above the bar is full width. Sheets (`showAppSheet`)
  always open on the root navigator, above the bar and the mini player, and
  keep their content above the home indicator.
- **Record**: Home's background; the record button is always visible without
  scrolling (content above scrolls, the dock is pinned). The header is one
  row: round 48 close, a glass "who is telling" capsule (56, radius 28,
  40 avatar, two lines) and, before a take, a 48 olive-tint topic pill (at
  most 40% of the row; icon only with enlarged text). During a take: no
  pill, a fixed narrator, a 56 px timer and a terracotta 30-bar meter.
- **Search**: follows the canvas (field + Cancel, no back chevron, glass
  filter chips, people card, recent-search chips, no tab bar), except that
  story results use Home's cards (owner decision).
- **Sizes** (owner decision 2026-12-29, slightly smaller than the boards):
  buttons 50, icons 22 / 18, tab bar and its Record button 60, card play
  button 36, story play button 64, Record page button 88. Tap targets stay
  at least 48.
- **Quick actions**: long press or the ⋯ button lifts the card into a
  blurred preview with a glass menu (iOS style); both open the same menu.
- **Motion**: values in `AppMotion` from the `Motion` board; Reduce Motion
  turns every one into a fade or nothing.

## UI style: adaptive
Screens use `lib/core/ui/app_ui.dart` (`AppScaffold`, `AppCard`,
`AppIconButton`). With **glass** (Liquid Glass, iOS 26/27 look via
`liquid_glass_widgets`):
- Glass needs content behind it: give image-rich screens a photo
  `background:`; others get the brand gradient (`AppBackground`).
- At most two glass layers on top of each other; lists of many cards use
  `GlassQuality.minimal` to keep scrolling smooth on mid-range Android.
- Text on glass must stay ≥ 4.5:1 — test on the busiest photo, in light and
  dark, and with iOS 27's transparency slider at "clear".
- Accessibility: Reduce Motion and Increase Contrast are respected
  automatically; tests run with solid surfaces (`AppUi.testWrap`).
- Lite mode (`AppUi.isLite`: Reduce Transparency / Increase Contrast,
  widget tests, or `--dart-define=GLASS_LITE=true` for GPU-less devices)
  draws plain surfaces: no shader, no blur, no blurred shadow, no screen
  capture. New glass widgets in `app_ui.dart` need the same lite branch.
- `AppScaffold` places the body **below** the glass bar
  (`GlassScaffold(extendBody: false)`): screens add no spacer for the bar.
  The bar: `leading` at the start edge (default: back when the page can
  pop), the title after it, `actions` at the end edge; icon buttons are
  48×48. `test/core/ui/app_scaffold_test.dart` checks the glass bar in
  English and Arabic, because screen tests draw the lite bar.
- A screen that ends in a dock passes `padBottom: false` and pads the dock
  itself (`SafeArea(top: false)`), so the dock reaches the bottom edge.
- iOS icons come from `CupertinoIcons` (`core/adaptive/`), whose font is the
  `cupertino_icons` package: without it every iOS icon is a "?" box.
- When Flutter ships official Cupertino Liquid Glass, swap the
  implementation inside `app_ui.dart` only.

## Colours (spec 11 "modern" palette)
Light / dark: sand `#F4F3EF` / `#0F0F0E`, surface `#FFFFFF` / `#1A1A18`,
line `#E3E0D8` / `#2E2D2A`, ink `#161513` / `#F2F1EC`, ink soft `#5E615C` /
`#A9ADA6`, olive `#2F6150` / `#8DC2AB`, on olive `#FFFFFF` / `#0F241B`,
olive tint `#E4EEE8` / `#1E2E27`, terracotta `#9C4A21` / `#E58A5A`, on
terracotta `#FFFFFF` / `#2A1408`, terracotta tint `#F3E1D6` / `#3A2418`.
`test/core/theme/contrast_test.dart` checks every text pair is >= 4.5:1.
Glass (`AppGlass`, `GlassSurface`, `BrandBackground` in
`lib/core/ui/app_glass.dart`) falls back to solid surfaces when Increase
Contrast is on; Home motion values are in `AppMotion`.

## Fonts
IBM Plex Sans + IBM Plex Sans Arabic (spec 11, replacing Inter + Cairo;
headings use the same family, bold). The display pair Fraunces (English) /
Aref Ruqaa (Arabic), `AppFonts.brandDisplay` / `brandDisplayArabic`, is for
the app name, the Home section titles, and (spec 20) the Family tab's title
and the name in its person sheet. Home v2 text styles
(`AppTextStyles.appName`, `sectionTitle`, `storyTitle`, `narratorName`,
`stripTime`, `homeSmall`, `newCount`) take `arabic:` for the per-language
line heights; 12 px is the floor for Home secondary lines (owner decision
2026-12-04, replacing the 15 px floor for those lines only).
`AppFonts.latin` + `AppFonts.arabic` (lib/core/theme/app_fonts.dart), bundled
from Google Fonts in `assets/fonts/` (static TTF per weight, licenses shown on
the app's licenses page). Arabic characters fall back to the Arabic font
automatically. To change fonts: run
`python3 <kit>/kit_tools/fetch_fonts.py assets/fonts "<Latin>" "<Arabic>"`,
update the `fonts:` section in pubspec.yaml and the two constants.

## App icon & splash
The icon is "ح بتحكي": the rationale, rules and minimum sizes are in
[brand/app_icon.md](brand/app_icon.md). Every icon and splash file is
generated from `tool/brand/build_icons.py`: the iOS single-size asset
catalogs (light, dark, tinted; dev/staging with a corner band), the Android
adaptive icons (vector foreground, background and monochrome layers, plus
legacy PNGs per flavour), the `assets/branding/` sources, the Play/App Store
icons and the Icon Composer layers. To change the icon:
```bash
python3 tool/brand/build_icons.py        # needs skia-python, fonttools, Pillow, Node + Playwright
python3 tool/brand/build_previews.py     # previews in docs/brand/icon/previews/
dart run flutter_native_splash:create    # native splash (sand / #171512)
```
Don't run `flutter_flavorizr -p android:icons,ios:icons`: it would replace
the adaptive and dark/tinted icons with flat PNGs.

## Screen checklist (each screen in the design → code)
- Matches the design at 375×812, and still works on a small phone (320 wide),
  a large phone and a tablet.
- Has all states: loading (skeleton/adaptive spinner), empty, error with
  retry, success, offline.
- Arabic RTL and dark mode checked.
- Touch targets ≥ 48×48, text contrast ≥ 4.5:1, works with large text
  (system font scale 1.3+), every icon button has a semantics label/tooltip.
- Motion: short (150–300 ms), purposeful; respects "reduce motion".
- Platform-adaptive: iOS look on iOS (Cupertino), Material on Android.

## Selects, choices and menus

Never use the Material dropdown, radio or popup menu in a screen. Use the
shared widgets in `lib/core/ui/app_select.dart` (exported by `app_ui.dart`):

- `AppSelectField<T>`: pick one value from a list (a person, a relationship
  type). Looks like `AppTextField`; opens a sheet of rows, with a search box
  when there are more than 8 options.
- `AppChoiceList<T>`: pick one of a few options that should always be
  visible (who can see this). Rows on one card with a radio indicator.
- `AppMenuButton<T>`: an overflow ("more") button that opens a sheet of
  actions. Mark delete-style items `destructive`.
