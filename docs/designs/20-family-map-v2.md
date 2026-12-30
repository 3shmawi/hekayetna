# 20 · Family map v2

Status: approved by the owner on 2026-12-30 · Flag: `family_tree_graph` (default becomes on) ·
PR title: `feat: family map in the new look, on for everyone`

Design: [Missing screens](https://claude.ai/artifact/AFan5RSkFLDzmPjibwXrfU), board
"3 · Family map" (map, someone selected, nobody added yet; light and dark).

## Why

The map from [spec 05](05-family-tree.md) is built, but off in production, so
the Family tab shows a list there. It also still has the look from before Home v2.

## What stays

The layout engine (`family_layout.dart`), kinship names, pan and zoom, search,
the long-press menu, `TreePainter`'s highlighted path, and building only the
people on screen. No backend change, no migration, no new route.

## What changes

1. **On for everyone.** `familyTreeGraphEnabledProvider` uses
   `defaultValue: true`; turning the flag off in PostHog brings the list back.
2. **Background**: Home's gradient; the dotted background goes.
3. **Header**: "Family" / «العيلة» in the display font, then the caption
   "{family} · 7 people · 56 stories". At the end: search, and **one** button
   for People & members. Inviting moves to that page, where it is the main button.
4. **People**: 56 avatar. Olive solid ring with stories, dashed ink-soft ring
   without, olive-tint halo for "me" and for the selected person. The story
   count is an olive badge at the top end, hidden at zero. Name 14/600, relation 12.
5. **Lines**: olive, 3 wide, 55% opacity. While someone is selected, the path to
   "me" is 100% and the rest 25%. Not confirmed stays dashed. The "son",
   "daughter" and "married" pills go, because the relation is under each name;
   the "not confirmed" pill stays.
6. **Controls**: one glass pill, centred above the bar: zoom out, zoom in, whole
   family, go to me. It moves up when the play row shows. The zoom percentage
   goes. The legend shows only when a relationship is not confirmed.
7. **Person sheet** (over the bar): avatar 56, name, "Your grandmother · 23
   stories"; **Play all** (olive) and **Record her** (terracotta) side by side;
   topic chips when there are two topics or more; the first stories; then "See
   all" and "Add a relative". Edit and Photos move to a ⋯ menu.
8. **Nobody added yet**: dashed circle, "Start with yourself", "Add the first
   person", and "I have an invite code" only when the person has no family.
9. **Loading** is a shimmer of circles and lines in the map's shape.
10. `family_tree_view.dart` is removed if nothing but its own tests uses it.

## Acceptance criteria

- **AC-1** With no flag value the Family tab shows the map; with `false`, the list.
- **AC-2** No line crosses a name or avatar (existing 300-person property test
  still passes with the new sizes).
- **AC-3** The last row of people can be panned clear of the controls, play row
  and bar, at 375×667 and 320×568.
- **AC-4** Selecting someone lights only the path to "me"; closing the sheet
  clears it.
- **AC-5** The sheet covers the bar; every action in it works, Edit and Photos included.
- **AC-6** Tap targets are at least 48 at 100% zoom; `expectAccessible()`
  passes; reduced motion shows the map without animation.
- **AC-7** Goldens: map, selected and empty, light/dark × English/Arabic.
- **AC-8** The integration test `family_tree_test.dart` covers open, whole
  family, tap, play all, close, find a person.
- **AC-9** `docs/features/family.md` and the canvas link in `docs/design.md` updated.
- **AC-10** Checked by the owner on a phone from TestFlight.

## Analytics

Unchanged from spec 05.

## Owner decisions (approved with the spec: both yes)

- **D1** Remove the "son / daughter / married" pills: **yes** · keep them.
- **D2** Invite moves from the map's header to People & members: **yes** · keep
  it in the header.
