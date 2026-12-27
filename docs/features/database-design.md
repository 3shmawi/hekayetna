# Database & access-control design

Status: migrations 0003–0007 run green against the local Supabase stack
(`supabase db start` + `supabase test db`, CLI 2.120.0, checked 2026-11-24).
The access tests are `supabase/tests/family_access.test.sql` and
`supabase/tests/family_fixes.test.sql`; CI runs them on every PR that touches
`supabase/`.

### Fixed in migration 0007 (review, 2026-11-24)
- **Creating a family** goes through `create_family_space(name)` (security
  definer): it inserts the space and the caller's `owner` membership in one
  transaction. A direct insert can't work under RLS (the creator isn't a
  member yet, and members can't add themselves).
- **Account deletion**: the user's stories, photos and grants go with the
  account (`on delete cascade`); family spaces, people and relationships stay
  with the family and forget their creator (`on delete set null`). The
  `delete-account` Edge Function removes the user's own files in Storage
  first (`storage_objects_of_user`, service role only).
- **An empty family is deleted** (migration 0017): when the last membership
  goes, a trigger deletes the space and everything in it; `leave-family` and
  `delete-account` then remove its files (`storage_objects_of_deleted_family`,
  which lists nothing while the family exists).
- **A space never loses its owner**: when the last owner leaves or deletes
  their account, the longest-standing member becomes owner.
- **Rows stay in their family**: `space_id` (and a membership's `user_id`)
  can't change after insert, so nobody can move a story or person into
  another family.
- **Editing sharing** (`SupabaseStoryRepository.updateStory`): old grants are
  removed before the new ones are written, so taking someone off a story
  takes their access away; a family story that stays a family story keeps
  its original snapshot.

## On the device (schema v3)

The drift database (`lib/core/local_db/`) is not the server schema. Version 1
(spec 12) has `local_rows`, `outbox_entries`, `sync_meta` and `listening`.
Version 2 (spec 13) adds, with an upgrade that keeps version 1 data:

| Table | One row per | Columns |
|---|---|---|
| `transfers` | story being sent | story_id (key), draft_id (unique), space_id, story (JSON), wav_path, file_path, content_type, bytes, storage_path, compressed, stage, attempts, next_try_at, last_error_kind, reuploaded, created_at, updated_at |
| `audio_files` | audio file kept | story_id (key), path, bytes, source (`own`/`downloaded`), pinned, last_played_at, created_at |

Version 3 (spec 14) adds `audio_pins`, emptied with the rest:

| Table | One row per | Columns |
|---|---|---|
| `audio_pins` | thing to keep on the phone | scope (`story`/`person`/`all`), target_id (`''` for `all`), created_at; key (scope, target_id) |

Whether a downloaded file is kept is computed from `audio_pins` alone;
`audio_files.pinned` only marks the member's own recordings. `listening`
now holds resume positions, and `sync_meta` keys `audio_skip:<story id>`
mark stories the member removed, so they aren't downloaded again by
themselves.

Paths are relative to the app support directory (the iOS container moves
between updates). No URL or token is stored. No server change.

Version 5 (spec 10) adds `cached_words` (story_id key, body JSON): the words
of stories the member has opened, removed with access.

## Transcripts (migration 0016)
| Table / column | Holds | Who |
|---|---|---|
| `story_transcripts` | one row per story: status, language, segments `[{startMs,endMs,text}]`, search vector | read: `can_access_story`; write: server functions only |
| `family_spaces.transcription_*` | the family owner's consent: on/off, provider, who, when | changed only by `set_transcription_enabled` |
| `stories.transcription_opt_out` | the creator's opt-out; setting it deletes the words | creator |
| `transcription_service`, `transcription_usage` | which provider exists; seconds used per month | no client access |

## Entity map

```
auth.users 1---1 profiles
profiles 1---* family_memberships *---1 family_spaces
family_spaces 1---* persons
persons 0---1 profiles        (linked_user_id, optional, late-bound)
persons *---* persons         (relationships: parent/child/spouse/sibling, pending|confirmed)
family_spaces 1---* stories
stories *---* persons         (story_narrators, ordered; story_people, mentioned)
stories *---* photos          (story_photos)
photos *---* persons          (photo_people)
stories *---* profiles        (story_recipients: access grants)
```

Three separate concepts, per the product spec:

- **Account** = `auth.users` + `profiles`. Authentication only.
- **Person** = `persons`. A real individual in the family network. No account
  required; a deceased person is a normal row. `linked_user_id` connects a
  person to an account later, never automatically.
- **Story** = `stories` + join tables. Narrators are ordered and individually
  identifiable; no merging of perspectives.

Phone numbers and national IDs appear nowhere. UUIDs everywhere.

## Access model

Every story has `visibility`: `private` (default), `selected`, `family`.

The access rule is uniform and lives in `can_access_story(story_id)`:

> Access = creator, OR (current space member AND holds a grant row in
> `story_recipients`).

Grant rows are produced in exactly two ways:

1. **Selected sharing**: the creator inserts one row per recipient. The insert
   policy requires the grantor to be the story creator, the grantee to be a
   current member of the story's space, and `grantee <> grantor` (nobody can
   grant themselves).
2. **Family sharing**: the `stories_family_share_snapshot` trigger
   materializes the full member list at the moment the story becomes
   `family`. This is a snapshot, not dynamic whole-family access.

Revocation semantics, each covered by the test suite:

- A member is removed or leaves → `memberships_delete_revoke_grants` deletes
  their grant rows in that space → access ends immediately.
- Removal is an explicit owner action through `remove_family_member`
  (security definer RPC). It records a row in `family_membership_removals`,
  so a removed member CANNOT rejoin with the unchanged invite code:
  `join_family_space` rejects them with `member_removed`. The owner can lift
  a block deliberately (owner-only delete on `family_membership_removals`)
  and share the code again. A member who leaves on their own is not blocked
  and can rejoin with the code. A direct SQL delete of a membership (owner
  via the dashboard) records no block; the app always uses the RPC.
- Any member who (re)joins is a new member: no grants, no historical
  stories. Re-sharing (`visibility` toggled to `family` again) materializes a
  fresh snapshot including them.
- Changing a story back to `private`/`selected` stops all family access
  because `can_access_story` checks current visibility.

Join tables (`story_narrators`, `story_people`, `story_photos`) are readable
exactly when their story is readable, so metadata never leaks an inaccessible
story's existence.

**Photo permissions are fully independent of story permissions.** A photo is
visible to its uploader, or to a member holding a row in `photo_recipients`
(materialized by `materialize_family_photo_share` when the photo's visibility
becomes `family`, the same recipient-snapshot rule as stories). Linking a
photo to a story via `story_photos` never widens either audience: the link
row is readable with story access, but the photo row and its file require
photo access. A private photo attached to a family story stays invisible to
the family; a family photo attached to a private story stays visible to its
photo audience. Membership removal deletes photo grants exactly like story
grants, and rejoining restores neither.

Joining a space happens through `join_family_space(invite_code)` (security
definer RPC). Direct membership inserts are owner-only, so nobody can
self-join an arbitrary space id. Owners cannot read other members' stories:
`stories_select` never checks ownership of the space, only the story rule.

## Storage

Two private buckets, `story-audio` and `family-photos`, with size and MIME
limits at the bucket level. Member uploads are namespaced by uploader:
`{space}/{uploader}/{story-or-photo}/{file}` (directory avatars use
`{space}/persons/{person}/{file}`). Files are uploaded before their metadata
row exists, so the insert policy cannot check ownership; the uploader segment
must equal `auth.uid()`, which stops one member from occupying, replacing, or
enumerating another member's staging paths. Read policies map the path back
to the story/photo and apply the same access functions, so a predictable URL
is useless without authorization. The object owner can always read and delete
their own objects, which is the cleanup path for orphans after a failed
metadata insert; the app deletes the uploaded object when the story insert
fails. There is no update policy: objects are immutable and retries are
delete-then-insert.

**Signed-URL residual access (known limit, by design):** a signed URL, once
issued, is usable by its holder until expiry even if their access is revoked
immediately after. This cannot be revoked. Mitigation: the app issues URLs
with a 15-minute TTL and re-mints on demand. Do not raise the TTL to "make
playback smoother"; cache the file locally instead.

**Orphan objects (operational cleanup required before production):** an
object whose metadata row never got created is normally cleaned up by the
app (delete-after-failed-insert) or by its owner, who can always see and
delete their own objects while still a member. Two cases outlive that path:
the app dies between upload and row insert, and the uploader is removed from
the space before cleaning up (membership gates even the owner branch, so a
removed member's orphans become unreachable). They use storage but nobody can
read them.

`0014_orphan_media.sql` finds them and **deletes nothing**. In the Supabase SQL
editor (or with the service role; app users are refused):

```sql
select * from public.orphan_media_counts();  -- files and bytes per bucket
select * from public.orphan_media();         -- the list
```

Listed: files older than 7 days (never under 24 hours) whose story, photo or
person row is gone. Other files of an existing story, and paths that aren't
ours, are left out. Removing them is the next step and waits for the owner to
look at the counts: it can't be undone, and it must go through the Storage API
(deleting `storage.objects` rows in SQL leaves the files behind).

## AI-ready extension points (not built)

Derived content must never bypass source permissions:

- `story_transcripts(story_id, text, engine, created_at)` — RLS: readable when
  `can_access_story(story_id)`.
- `story_summaries(story_id, text, engine, created_at)` — same policy.
- Generated content is always keyed to its source recording and labeled with
  the engine that produced it.

## Migrations

1. `20261123000100_schema.sql` — tables, constraints, indexes, helper
   functions, triggers (family-share snapshot, grant revocation, profile
   bootstrap).
2. `20261123000200_rls.sql` — RLS enabled and policies on all 12 tables.
3. `20261123000300_storage.sql` — private buckets, size/MIME limits, storage
   object policies with deny-on-parse-error path helpers.

`20261123000400` to `0011` are described where they are used.
`0012_sync_manifest.sql` (spec 12, additive): `updated_at` on
`relationships`, `photos` and `family_memberships`; server-written touch
triggers (a story's `updated_at` also changes with its join rows, a photo's
with its people, a member's with their display name); and
`sync_manifest(p_space)`, **security invoker**, so row-level security decides
which `[id, updated_at]` pairs a phone gets. `authenticated` only.
pgTAP: `supabase/tests/sync_manifest.test.sql`.
`0013_person_dates.sql` (spec 09, additive): `persons.birth_date`,
`death_date`, `show_mercy_line`, with the same row-level security as the rest
of `persons`. pgTAP: `supabase/tests/person_dates.test.sql`.
`0015_push_tokens.sql` (spec 17, additive): `push_tokens` (select and delete
own rows; writes only through `register_push_token`, security definer) and
`push_sent` (service role only), both deleted with the account. pgTAP:
`supabase/tests/push_tokens.test.sql`.
