# Family map (specs 05 and 20)

The Family tab is the family map: everyone as circles joined by ropes, over
Home's gradient. Design: the canvas linked in [design.md](../design.md),
approved 2026-12-30. Spec: [20-family-map-v2.md](../designs/20-family-map-v2.md).

## Layers
- `domain/family_graph.dart`: people, confirmed and pending relationships, story counts per narrator, kin paths.
- `domain/kinship.dart`: kin path to an ARB `kinshipLabel` select key. Arabic wording is unreviewed.
- `domain/family_layout.dart`: pure Dart layout (generations, couples, mirrored for RTL, ropes, label metrics). Geometry is tested without widgets.
- `presentation/family_tree_canvas.dart`: pan and zoom (0.08 to 1.8), only the people on screen are built, the control pill and legend.
- `presentation/family_tree_page.dart`: header, search, empty and error states.
- `presentation/family_tab_page.dart`: flag, background and loading.
- `presentation/person_sheet.dart`: the person sheet and the long-press menu.
- `presentation/family_tree_providers.dart`: `familyGraphProvider` and the flag provider.

## Behaviour
- **Header:** "Family" in the display font, then "{family} · 7 people · 56 stories" (a long name ellipsizes, the counts stay). Two buttons: search and **People & members** (`family_manage_button`). Inviting is on that page.
- **Search:** up to five matches in a card over the map. A tap outside, picking someone or leaving the tab closes it; picking moves the map to them.
- **People:** olive ring with stories, dashed ring without, a tint halo for "me" and the selected person, the story count at the top end (hidden at zero).
- **Ropes:** olive at 55%. While someone is selected, the path to "me" is full and the rest 25%. A relationship not confirmed yet is dashed and carries the "Not confirmed" label; confirmed ones have no labels. The legend shows only when something is not confirmed.
- **First view:** the whole family when everyone fits with circles of at least 48; a bigger family opens centred on "me" at 100%.
- **Controls:** one glass pill above the floating bar and mini player: zoom out, zoom in, whole family, go to me.
- **Person sheet:** name and "relation · N stories", **Play all** and **Record her / him / yourself**, topic chips when there are two topics or more, the first three stories, **See all** and **Add a relative**. The ⋯ menu has Photos and Edit person.
- **Nobody added yet:** "Start with yourself" and a button to People & members. Someone with no family at all sees `FamilyHomeScreen`, which offers creating or joining one.
- **Loading:** a shimmer in the map's shape (still with reduced motion).

## Layout rules
- Sizes are in `TreeMetrics` (avatar 56, row 168, label box 104 x 44, siblings at least 116 apart) and do not follow the system text size: the map is zoomed by the user. Labels hide below 75% zoom, and shrink to their box on large screens.
- No rope crosses a name or a circle (tested with 300 people).
- Opening, fit, go to me and search use the area not covered by the controls and the bar; the last row can be panned above them.

## Feature flag
`family_tree_graph` is on for everyone (dev, staging and prod). In production the owner can turn it off from PostHog (kill switch); the Family tab then shows the People & members list. The switch reaches only people who allowed usage data.

## Analytics
`family_tree_opened`, `family_tree_zoomed` (`via`), `person_sheet_opened`, `person_play_all`, `person_record_started`, `person_long_press_action` (`action`).

## Tests
`test/features/family/presentation/family_map_test.dart`, `family_tree_canvas_test.dart`, `person_sheet_test.dart`; goldens in `test/golden/family_tree_golden_test.dart`; `integration_test/family_tree_test.dart`.

## Known gaps
Photos on nodes are not done. Great-aunts, step relations and long paths show "Relative". Parents with children but no recorded marriage get no line between them, so the line to their children starts in the gap.

## People & members (`/family/manage`)

`FamilyHomeScreen` is a thin page: it wires `currentSpaceProvider`,
`membersProvider`, `personsProvider` and the actions into the pure
`PeopleMembersView` (spec [21](../designs/21-family-pages.md)). The view
shows, top to bottom:

- **Invite family** (`people_invite`, opens `/family/invite`). The family's
  name is on the map and the code is on the Invite page only;
- the one-time seed card that offers the welcome-screen names as people
  (`seed_tree_add` / `seed_tree_dismiss`);
- the members with accounts: the owner first, then you, then by name, marked
  "You · Owner" and "Hidden for you". Every other member has a menu with
  Report and Hide / Show again, plus Remove member for the owner (confirm
  dialog); there is no menu on your own row;
- the people, most stories first and then by name. The count is of the
  stories you can hear, taken from the feed already loaded; while it is
  loading or if it fails the list shows without counts. With no stories, the
  years if there are any. A tap opens the person page;
- **Add a person** (`people_add_person`), or an empty state that offers to
  add the first person.

The page is inside the Family tab, so the bottom bar stays. It uses the same
background and groups as Settings.

The list/tree toggle is gone: the Family tab is the map.

**Leave the family** is at the bottom of this screen. On a person's page,
whoever added them or the family owner can remove them from the tree, and
whoever added a photo can delete it. Rules: [safety.md](safety.md).
