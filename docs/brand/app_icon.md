# App icon: "ح بتحكي" (the letter is telling)

![Hekayetna icon](icon/store/app-store-icon-1024.png)

**Concept.** ح is the first letter of حكايتنا. Here it is drawn by hand,
not taken from a font, and it is speaking: two terracotta echo arcs leave its
open bowl. The olive background is the family tree. The white letter is the
paper the story is kept on. Terracotta is the voice, and it appears only on
the element that means voice. The icon says "our story, told aloud" and is
Arabic first. For people who don't read Arabic, it still works as a shape:
one bold letterform and two marks.

Checked against Apple's HIG → App icons (change log dated 28 Oct 2026),
Xcode → "Configuring your app icon", Android → "Adaptive icons" and Google
Play → "Icon design specifications", all read on 2 Dec 2026.

## Exploration (6 ideas, judged at 29 / 40 / 60 px)
![Six concepts](icon/previews/exploration.png)

| # | Idea | Verdict |
|---|---|---|
| 1 | ح speaking | **Chosen.** The only one that is ours alone. At 29 px it reads as one letter + two marks, and nothing like a podcast or voice-memo app. |
| 2 | Olive sprig + voice | Breaks into twigs at 29 px and looks like an eco app. An olive doesn't say "voice". |
| 3 | Hands holding a voice | Reads as a flower or a little person. |
| 4 | Generations (nested arches) | Reads as a rainbow or a fingerprint. |
| 5 | Speech bubble that is a door | Says "chat app" and sits too close to WhatsApp and Messages. |
| 6 | Olive-shaped speech bubble | Reads as a mango or a peach. |

## Construction
![Construction](icon/hekayetna-icon-construction.svg)

- **Grid:** 1024 × 1024 canvas, 64 px modules, square and unmasked (the
  system applies the corner mask). Text is converted to outlines.
- **Letter:** one monoline stroke, weight 84, round caps and joins. The
  path is tooth → flat head → sharp pen-turn → diagonal sweeping back → bowl
  → tail. The bowl follows a circle of r 214. It reaches further left than
  the head's tooth, as in naskh. That proportion and the sharp turn are what
  make it read as ح, not "Z" or "2". There is **no dot**: a dot inside the
  bowl would make it ج, and one above would make it خ.
- **Voice:** two arcs of weight 64 share one centre, O, in the mouth of the
  bowl (r 184 and r 292, sweeping −35° → 19°). They tilt upward, the way a
  voice leaves a mouth. They stay at least 44 px from the letter and from
  each other, so they never touch it, even at 29 px.
- **Placement:** the mark measures 624 × 622 (61 % of the canvas). Its centre
  sits at (518, 508): slightly right, because the letter carries the
  weight on the left, and slightly above centre, the optical centre.
- **Colour:** three colours only. Olive `#3F6B5C` with a gentle vertical
  gradient (`#487968` → `#365D50`, ±4.5 % lightness), surface `#FFFDF8`, and
  terracotta for voice. On the olive background the voice uses the brand's
  dark-surface terracotta `#E08A5C`. Light terracotta `#9C4A21` measures
  **1.02 : 1** against olive, so it would vanish (and turn into the same grey
  in tinted mode). Contrast: letter 6.0 – 7.3 : 1, voice 2.3 – 2.8 : 1 (a
  graphic, not text). No gold, no gloss, no custom shadows: the system adds
  Liquid Glass light itself, and the HIG asks you not to bake it in.

## Variants
| Where | File | Notes |
|---|---|---|
| iOS default | `ios/…/AppIcon-prod.appiconset/AppIcon.png` | 1024, sRGB, no alpha, single size (Xcode makes the rest) |
| iOS dark | `AppIcon-dark.png` | transparent background; letter `#8DB8A6`, voice `#E08A5C` (the dark-mode tokens) |
| iOS tinted | `AppIcon-tinted.png` | grayscale; letter white, voice 70 % grey, so the hierarchy survives the tint |
| iOS 26+ (Icon Composer) | `docs/brand/icon/icon-composer/0-background.svg`, `1-letter.svg`, `2-voice.svg` | layers ready to import on a Mac (see below) |
| Android adaptive | `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` + `drawable/ic_launcher_{background,foreground,monochrome}.xml` | vector layers, 108 dp canvas; mark 48.7 dp wide, farthest point 28 dp from centre (66 dp safe zone = 33 dp) |
| Android themed | `ic_launcher_monochrome.xml` | the same shape in one colour (Android 13+) |
| Android < 8 | `mipmap-*/ic_launcher.png` (main, prod, dev, staging) | rounded square, 48–192 px |
| Play Store | `docs/brand/icon/store/play-icon-512.png` | 512 × 512, 32-bit PNG, sRGB, full square, no shadow, 21 KB |
| App Store | `docs/brand/icon/store/app-store-icon-1024.png` | same as the iOS default |
| dev / staging | `AppIcon-dev`, `AppIcon-staging`, flavour `drawable/ic_launcher_foreground.xml` | iOS: diagonal band across the bottom-start corner, "DEV" (ink) / "STG" (sand). Android: a pill under the mark, inside the safe zone |
| Splash | `assets/branding/splash*.png` → `flutter_native_splash.yaml` | the mark alone: olive + `#9C4A21` on sand `#F6F1E7`, and `#8DB8A6` + `#E08A5C` on `#171512` (5.4 – 8.3 : 1) |
| Masters | `docs/brand/icon/*.svg` | 1024 vector files (outlined), open in Figma or a browser |

## In context
| iOS light | iOS dark |
|---|---|
| ![](icon/previews/ios-home-light.png) | ![](icon/previews/ios-home-dark.png) |

![Android light](icon/previews/android-home-light.png)
![Android dark](icon/previews/android-home-dark.png)
![Android themed](icon/previews/android-home-themed.png)

| App Store | Google Play |
|---|---|
| ![](icon/previews/app-store-listing.png) | ![](icon/previews/play-store-listing.png) |

The other app icons in these mock-ups are simplified stand-ins drawn to show
colour contrast. They are not those apps' real artwork. Hekayetna is the only
muted, earthy tile in the row: the olive is far from WhatsApp's bright green,
and the letter shape is nothing like the waveform of Voice Memos.

## Do / don't
- **Do** keep the mark exactly as drawn: one weight for the letter, one for
  the voice, and the shared centre O.
- **Do** use `#E08A5C` for the voice on olive or any dark surface, and
  `#9C4A21` on sand or white.
- **Do** keep the mark alone, with no wordmark, inside the icon.
- **Don't** add a dot, and don't swap in a font glyph: ح must stay custom.
- **Don't** let the arcs touch the letter, add a third arc, or animate them
  into a waveform.
- **Don't** use terracotta for the letter or the background. It means voice.
- **Don't** add gloss, bevels, drop shadows or a gold accent, and don't put
  the mark on a photo.
- **Don't** mirror the letter for LTR. ح is ح in both languages.

## Minimum sizes
- Full icon: legible down to **29 × 29 px** (iOS Settings @1x) and 20 pt
  notifications.
- Mark alone (splash, in-app, print): at least **24 px / 6 mm** wide, with
  clear space around it of at least the letter's weight (84 / 624 of the
  mark's width).

## Change the icon
All files are generated from one source, `tool/brand/build_icons.py` (geometry,
colours, placement). Don't hand-edit the PNGs or the Android XML.
```bash
pip install skia-python fonttools pillow   # once; Node + Playwright are needed too
python3 tool/brand/build_icons.py           # icons, layers, splash images, Android vectors
python3 tool/brand/build_previews.py        # previews + exploration board
dart run flutter_native_splash:create       # native splash from assets/branding/splash*.png
```
Don't run `flutter_flavorizr -p ios:icons` or `android:icons`. They would
replace the single-size iOS sets (and lose the dark and tinted variants) and
the adaptive Android icons with flat PNGs.

**Icon Composer (iOS 26+ Liquid Glass, optional, on a Mac):** in Xcode, open
Developer Tool → Icon Composer and set the background to the olive gradient
(or import `0-background.svg`). Add `1-letter.svg` and `2-voice.svg` as two
layers in one group. Set the Dark appearance to letter `#8DB8A6` / voice
`#E08A5C` and Mono to white / 70 % grey. Save as `AppIcon.icon` in
`ios/Runner/`. Until then, iOS builds a Liquid Glass icon from the asset
catalog above. Per Xcode's docs, it splits the large simple shapes into
glass layers.
