# Spec 19 · Safety, terms, and leaving cleanly

Status: approved by the owner's request of 2026-12-27 ("fix all four problems") · no flag: store rules apply to everyone
Depends on: 04, 05, 06, 12 · Backend: `0017_safety_and_leaving.sql`, function `leave-family`
The EGM review plugin was not available in this session; the access rules are proven in `supabase/tests/safety_and_leaving.test.sql`.

## Why

- Google Play and Apple ask apps with user content for accepted terms before
  the first upload, in-app reporting of content **and** people, and a way to
  block someone (checked 2026-12-26).
- People couldn't delete a photo, remove someone from the tree, or leave.
- After the last member left, the family's name and tree stayed forever.
- The consent text said "anonymous", but usage data carries the account id.

## 1. Terms before the first contribution

- A sheet, "Before you share", with five short rules and **I agree**. Asked
  the first time the member does any of: create a family, join a family,
  start a recording, import a file, save or send a recording, add or edit a
  person, add a photo. Closing it cancels only that action; a finished
  recording is never lost. Listening never asks.
- The answer is kept on the phone per account (works offline), then sent to
  `terms_acceptances`; a failed send is repeated at the next start.
- A new version of the rules (`Terms.version`) asks again.
- The sheet links to the full terms once the website has an address.
- The server doesn't refuse uploads without it: older app versions would break.

## 2. Report, and hide a member

- **Report** on: a story someone else recorded, a photo someone else added, a
  person's page, a member. One sheet: a reason (required) and a note (up to
  500 characters). Never shown for your own content. Needs the internet.
- Reports go to the app's owner, not to the family owner, who may be the one
  reported. A daily check emails the owner while a report is open.
- **Hide this member**: their stories and photos disappear for you, at once
  and in every query (`can_access_story`, `can_access_photo`), with no push.
  They aren't told. What you share with the family still reaches them; the
  text says so. **Show again** brings everything back.
- No automatic filter of recordings: the app is private to a family and audio
  isn't scanned. Reporting, hiding and removal are the tools.

## 3. Delete and leave

| Action | Who | What happens |
|---|---|---|
| Delete a photo | who added it | the row, then the file |
| Remove a person from the tree | who added them, or the family owner | relationships and links go; stories and photos stay |
| Leave the family | any member | you lose access at once; what you shared stays; the longest-standing member becomes owner if you were the last owner |
| Leave as the last member | – | the family, tree, stories, photos and files are deleted |

All online only: each changes what others see.

## 4. Nothing left behind

- A trigger deletes a family when its last membership goes, whichever way.
- `leave-family` and `delete-account` then remove its files. A failure leaves
  files that `orphan_media()` lists.
- Families that were already empty are only counted
  (`select public.empty_family_count()`): deleting them can't be undone, so
  the owner decides.

## 5. Consent text

"Anonymous" is gone: usage data is linked to an account number, never to
names or recordings.
