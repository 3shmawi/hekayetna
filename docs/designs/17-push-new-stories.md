# Spec 17 · Push: "a new story was shared with you"

Status: built without a push SDK (see Deviations); **not live** until the owner's Firebase and APNs setup · [feature doc](../features/push.md)
PR title: `feat: get a notification when family shares a story with you`
Branch: `feat/17-push` · Depends on: 12, 15 · Flag: `push`

## Why

The best moment in the app is "Sitto recorded something for you". Today
nobody knows until they open the app. Push also wakes the sync engine so
the story is already on the phone when they tap.

## Design references (`#artboard-R7Memories`, notification examples)

Notification copy (names only when the user turned names on, spec 15 D1):
- New story: "Sitto Fatma shared a story with you" / "ستو فاطمة شاركتك
  حكاية" (names on) · "A new family story was shared with you" (names off).
- Someone joined (to the family owner): "Nour joined the family".
- Grouped per family on Android; at most one notification per story.

## Code to read first

`scripts/add_module.sh` (the kit's push module: run `add_module.sh push`
first and build on what it adds), `supabase/functions/delete-account/`,
`lib/core/notifications/**` (spec 15), `lib/core/sync/**` (spec 12),
Supabase guide: <https://supabase.com/docs/guides/functions/examples/push-notifications?platform=fcm>.

## Scope

1. **Client**: `firebase_messaging` (via the kit module; pin + date), token
   saved on sign-in and refresh, deleted on sign-out. A data message
   `{type: new_story, story_id}` triggers a sync; the tap opens the story
   after the sync (or the cached row). The permission is the same pre-prompt
   as spec 15 (one prompt for both).
2. **Backend**: migration `00NN_push_tokens.sql`: `push_tokens(user_id,
   token, platform, locale, show_names, updated_at)`, RLS: a user reads and
   writes only their own rows; pgTAP for it. Edge Function `notify` called by
   a database webhook on insert into `story_recipients` (and
   `family_memberships` for "joined"); it looks up tokens with the service
   role, writes the localized text per token, sends through FCM HTTP v1
   (APNs through FCM). One message per (story, recipient); retries on 5xx;
   invalid tokens deleted.
3. **Secrets**: the Firebase service-account JSON lives only in Supabase
   function secrets (`supabase secrets set`), never in the repo, CI logs or
   the app. `GoogleService-Info.plist` / `google-services.json` are
   publishable config, per flavour, as the kit module says.
4. **Privacy**: the payload carries ids only; the text has no story title;
   names only when `show_names`. The privacy policy and Play "Data safety"
   (`store/play_app_content.json`) list push tokens.

## Acceptance criteria

- **AC-1** Token lifecycle (unit tests with a fake messaging client).
- **AC-2** pgTAP for `push_tokens` (own rows only; anon nothing).
- **AC-3** Edge Function tests (Deno) for text per locale and names setting,
  de-duplication, invalid-token cleanup.
- **AC-4** A story shared with B notifies B's two devices once each, and
  the tap opens the story offline-ready (manual on both platforms).
- **AC-5** Docs: security.md (secrets, data flow), release.md (Firebase and
  APNs setup), privacy policy, store data safety.

## Analytics

`push_received` {type}, `push_opened` {type}. No ids.

## Deviations (as built)

- **No Firebase package, iOS entitlement or config files yet.** Shipping them
  without a project would risk signing and store builds. A `PushClient`
  interface with an inert default stands in; the remaining adapter work is in
  release.md → "Push notifications". `scripts/add_module.sh push` was not run
  (it needs the kit repository).
- The message is an FCM notification with a data part, not data only, so it
  shows when the app is closed without background code. Syncing before the
  tap needs the background handler (not built); the tap syncs first.
- Android: FCM HTTP v1 has no notification group field, so there is no group
  per family. One channel (`family`), a tag and collapse key per story; iOS
  groups by family with `thread-id`. All are hashes, not ids.
- Added copy the spec doesn't give (masculine and unknown gender, "joined"
  without names): features/push.md, for the owner's review.
- `push_tokens` is written through functions, not directly; `push_sent` is
  new. No trigger in the migration: the webhooks are set up in the dashboard,
  which does not retry them.
- "Joined" uses the profile name if the new member has no linked person yet,
  and the no-name text if neither exists.
- AC-4 (two real devices) is not done. AC-5: `website/` and `store/` are not
  in the repository; the privacy sentence is in security.md.
