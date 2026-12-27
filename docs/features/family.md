# Family tree (spec 05, in progress)

Status: partial. See the PR checklist for what is and is not done.

## Layers
- `domain/family_graph.dart`: people, confirmed and pending relationships, story counts per narrator, kin paths.
- `domain/kinship.dart`: kin path to an ARB `kinshipLabel` select key. Arabic wording is unreviewed.
- `domain/family_layout.dart`: pure Dart layout (generations, couples, mirrored for RTL, ropes, label metrics). Geometry is tested without widgets.
- `presentation/family_tree_canvas.dart`: pan and zoom (0.5 to 1.8), nodes virtualized, pills hidden below 75%.
- `presentation/family_tree_page.dart`: header (name, counts, search), loading, empty and error states.
- `presentation/family_tree_providers.dart`: `familyGraphProvider` and the flag provider.

## The Family tab (fixed 2026-11-29)
`FamilyTabPage` opens the tree full screen with the family's own name
(artboard Family). Before this fix the tab still opened the old list screen,
and the tree only appeared behind a "Tree" toggle, squeezed into a 560px box.
The tree header has search, invite and **People & members**
(`/family/manage`): the directory list, add a person, members and removing a
member (the previous screen, `FamilyHomeScreen`). The empty tree offers
"Add a person", which opens the same screen.

Zoom controls float over the tree at the end side, with the zoom % at the
top of that column (artboard). They used to sit in a column beside the tree,
which cut the tree short and clipped people at its edge.

## Feature flag
`family_tree_graph` is always on in dev and staging. In production it follows the remote flag (off until the owner turns it on). When off, the Family tab shows the People & members list.

## Known gaps
Person sheet, play-all queue, long-press menu, photos on nodes, goldens, AC-10 performance and the AC-11 integration test are not done. Great-aunts, step relations and long paths show "Relative".

## People & members (`/family/manage`)

`FamilyHomeScreen` is a thin page: it wires `currentSpaceProvider`,
`membersProvider`, `personsProvider` and the actions into the pure
`PeopleMembersView`. The view shows:

- the family card: name, invite code and an **Invite family** button
  (opens `/family/invite`);
- the one-time seed card that offers the welcome-screen names as people
  (`seed_tree_add` / `seed_tree_dismiss`);
- the members with accounts: the owner is marked, "You" marks your row; every
  other member has a menu with Report and Hide / Show again, plus Remove
  member for the owner (confirm dialog);
- the people list (opens the person page) with an add-person action, and an
  empty state that offers to add the first person.

The list/tree toggle is gone: the Family tab is the tree.

**Leave the family** is at the bottom of this screen. On a person's page,
whoever added them or the family owner can remove them from the tree, and
whoever added a photo can delete it. Rules: [safety.md](safety.md).
