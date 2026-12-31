# Invite and profile (spec 06, in progress)

Status: partial. See the PR checklist for what is and is not done.

## Flow
- Owner opens the invite page (`/family/invite`, from People & members, which the
  family map opens, or Home's add-family button): short code (`7K4-QM9`), QR code, WhatsApp, share and
  copy buttons, and rotate code (owner only).
- The invited person opens the link (or types the code on the first-run
  screen). `/join/<code>` shows the family name and member count
  (`preview_family_by_code`) and joins only after a tap (`join_family_space_by_code`).
- After creating or joining a family the app asks once "What does the family
  call you?" when the person has no name. Cancel skips it; Settings > Account >
  Your name can set it later.

## Rules
- The code is validated in the app (`domain/invite_code.dart`) and again by
  the backend. Hostile input never reaches a query.
- The old UUID code still works (`join_family_space`).
- Names are 1 to 40 characters. Blank names show as "Family member".
- Migration `0011_profile_names.sql`: new profiles do not take the email
  prefix as a name. Existing rows are not rewritten (see `docs/backend.md`).

## Invite someone to hear this (spec 16, flag `share_and_search`)
- The creator's story preview on Home has **Invite someone to hear this**
  when the family has a short invite code (anyone who can open the invite
  page). It opens the same invite page and link.
- The phone remembers `{story, family, time, members at that time}`
  (`share.pending_invites` in preferences): 30 days, 20 at most, never sent
  anywhere. Forgotten at sign-out, account deletion, when the story is gone
  and when the family changes.
- When someone new appears among the members, Home shows one card at a time,
  oldest invite first: "Nour joined. Let her hear ...?" (neutral words when
  the gender is unknown). An anniversary card comes first.
  **Share** adds that person to the story's listeners; a private story
  becomes "selected" with only them. **Not now** ends it for that pair.
- Sharing reads the story and the members fresh from the server, so nobody
  is dropped. Offline, or with a change still waiting to be sent, it says so
  and keeps the card.
- A story shared with the family never asks. **Note:** the backend's family
  share is a snapshot, so someone who joins later cannot hear such a story;
  see [spec 16](../designs/16-join-and-share.md) → Deviations.
- The join screen says: "You'll hear the stories people choose to share with
  you. Nothing you record is shared until you choose."
- Analytics: `story_share_suggested`, `story_share_suggestion_accepted`,
  `story_menu_action` {action: invite_to_hear}. No names, ids or codes.

## Invite page (spec [21](../designs/21-family-pages.md))
- "Send this to your family" and who they will join, **Send on WhatsApp**
  (share sheet if it does not open), then **Copy invitation** (**Copy link**
  once there is a website) and **Show QR** side by side (stacked with large
  text), the code with its own **Copy**, **Share another way** and which
  stories new members hear. **Change the code** is in ⋯, owner only.
- The code is shown here only, never in logs, analytics or errors.
- While it loads there is a shimmer; a failed load has Retry; no family or no
  code says so, with a way out.
- Analytics: `invite_opened` {from}, `invite_link_shared` {via:
  whatsapp|copy|qr}, `invite_shared` {via: share}, `invite_code_rotated`.

## Paste your invite and joining (spec 16, flag `join_links`)
`join_links` is on for everyone; setting it to false in PostHog turns paste
off (only for people who allowed usage data).
- With no website the message carries the code and says where to paste it.
- "Joining a family? Paste your invite" on the sign-in screen, at `/join` (the
  welcome screen's invite button) and on the first-run family screen. A code,
  a link or a whole message works; only one valid code is taken.
- Android has a Paste button (clipboard read on tap only). iOS uses the
  field's own system Paste menu.
- An invite entered or opened while signed out is kept 24 hours and opens the
  confirm screen after signing in; dropped once used or cancelled and at
  sign-out.
- The confirm screen shows the family, its member count and what you will
  and won't share. An invalid invite offers **Paste another invite** (flag on)
  and Cancel. Offline it offers Retry instead of "not valid". Someone already
  in the family is let back in: the backend does not tell the two apart.
- `website/j.html` is the page for people without the app (not deployed; see
  release.md).
- Analytics: `join_opened` {via: link|paste|code}, `join_previewed`,
  `join_completed`, `join_failed` {reason}. No codes or names.

## Demo & post
- Hook: "Paste the family's message and you're in."
- Scenario: `integration_test/join_share_test.dart`.
- Caption (en): No password to remember: paste the invite, type the code from
  your email, and hear your family. #Hekayetna #FamilyStories
- Caption (ar): من غير باسورد: الزق الدعوة، اكتب الكود اللي في الإيميل،
  واسمع عيلتك. #حكايتنا

## Not done
- Links that open the app need a domain (spec 28).
- A person's own page is not redesigned yet (spec 22).
- The join screens are not drawn in the design; they reuse the same parts.
- Arabic copy is unreviewed, and the pages are not yet checked on a phone.
