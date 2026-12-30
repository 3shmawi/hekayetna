# 21 · Family pages: people and members, invite, join

Status: approved by the owner on 2026-12-30, D1 to D3 included · Flag: `join_links` (default becomes on) ·
PR title: `feat: family pages in the new look, paste your invite for everyone`

Design: [Missing screens](https://claude.ai/artifact/AFan5RSkFLDzmPjibwXrfU), board
"4 · Family pages" (people and members, invite). The join screens are not
drawn; they reuse the same parts, described below.

## Why

- Inviting moved from the map to People & members (spec 20), so that page has
  to make it obvious.
- In production an invite message carries an app link that WhatsApp does not
  make tappable, and there is nowhere to paste the message. Paste your invite
  is built (spec 16) but off.
- These pages still have the look from before Home v2.

## What stays

Every action, rule and check: member menu (report, hide, remove), leaving, the
code format and its validation, the 24-hour stored invite, asking before
joining, terms before joining. No migration, no new route, no backend change.

## What changes

1. **Paste your invite is on for everyone.** `joinLinksFlag()` uses
   `defaultValue: true`; setting `join_links` to false in PostHog turns it off
   for people who allowed usage data. It appears on sign-in, at `/join`, and
   on the first screen of someone with no family.
2. **All these pages**: Home's gradient (`AppScaffold(brand: true)`), glass
   groups like Settings, the bottom bar visible with Family selected. Join is
   the exception: it has no bar, because the person may not be in a family yet.
3. **People & members**, top to bottom:
   - Title and back. The add icon in the header goes; "Add a person" is below.
   - **Invite family**, the page's one filled button. The card with the family
     name and code goes: the name is on the map, the code is on Invite.
   - The one-time card offering the names typed on the welcome screens stays.
   - **Members**: the owner first, then you, then by name. Under each name:
     "You · Owner", "Hidden". The ⋯ menu stays, never on your own row.
   - **People**: "23 stories" under the name (the ones you can hear), most
     stories first, then by name. With no stories, the years if there are any.
   - **Add a person** (secondary), then **Leave the family** (terracotta text).
4. **Invite**:
   - "Send this to your family" and who they will join.
   - **Send on WhatsApp**; under it, side by side, **Copy** and **Show QR**.
     Copy says "Copy invitation" until there is a website, then "Copy link".
   - The code, large, with its own Copy.
   - Share another way, and the line about which stories new members hear.
   - Change the code stays in ⋯, for the owner only.
   - The layout used while the flag was off is deleted.
5. **Invite, loading and errors**: today a failed load leaves an empty page.
   It becomes a shimmer, then an error with Retry.
6. **Join, paste** (`/join`): title, one field, Paste (Android), Continue, Cancel.
7. **Join, confirm**: a round olive family icon, "Join this family?", the
   family's name, "4 members", what you will and won't share, **Join**,
   Cancel. The sharing line now always shows; it was behind `share_and_search`.
   An invalid invite offers **Paste another invite** as well as Cancel.

## Not in this spec

- **A person's own page** (relationships, photos, editing): not drawn yet. It
  gets a design with spec 22, next to remembrance.
- **Links that open the app**: needs a domain (spec 28).
- Stories shared with the whole family before someone joined stay unheard by
  them, as today (spec 16 → Deviations).

## Privacy and safety

- The invite code lets someone into the family, so it is never in logs,
  analytics or errors, and it is no longer shown on People & members.
- Pasted text is read only when the person taps Paste, and only one valid
  code leaves the field. Existing hostile-input tests stay.
- Story counts come from the stories already on the phone that this person
  may hear. No new request, nothing revealed about others' stories.

## Analytics

Unchanged events: `invite_opened`, `invite_link_shared`, `invite_shared`,
`invite_code_rotated`, `join_opened`, `join_previewed`, `join_completed`,
`join_failed`. No names or codes.

## Acceptance criteria

- **AC-1** With no flag value, pasting an invite works on sign-in, at `/join`
  and with no family; with `false`, those entries are gone.
- **AC-2** People & members shows the order, counts and menus above; the owner
  alone can remove; nobody has a menu on their own row.
- **AC-3** The code appears on Invite only. A member who is not the owner has
  no "Change the code".
- **AC-4** Invite shows loading, error with Retry, and content; offline too.
- **AC-5** Join: valid, invalid, offline and already-joining states, each with
  a way out. Terms still come first.
- **AC-6** Tap targets at least 48, `expectAccessible()`, no overflow at 320
  wide or at text scale 2.0, Arabic and English.
- **AC-7** Goldens for the four pages, light/dark × English/Arabic.
- **AC-8** `integration_test/join_share_test.dart` covers paste, sign in,
  join, then People & members → Invite.
- **AC-9** `test/security/` stays green, including the hostile invite links.
- **AC-10** `docs/features/family.md`, `invite.md` and `release.md` updated.
- **AC-11** Checked by the owner on a phone from TestFlight.

## Decisions for the owner

| # | Question | Proposal |
|---|---|---|
| D1 | Turn "Paste your invite" on for everyone? | Yes: until there is a domain, it is how a WhatsApp invite works |
| D2 | Remove the family name and code from People & members? | Yes, the code stays on Invite |
| D3 | Sort people by most stories? | Yes, then by name |

The EGM review plugin was not loaded in this session, so this spec has not had
an outside review.
