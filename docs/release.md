# Release & CI/CD (GitHub Actions)

**You never build by hand.** Open a PR → checks run. Merge to `main` → a new
version is built and uploaded to Google Play and App Store Connect.

## How the version is chosen
`scripts/next_version.sh` reads the Conventional Commit messages merged since
the last `v*` tag (squash-merge PRs so the PR title is the commit):

| Commits | Result |
|---|---|
| `feat: …` | minor — 1.4.2 → 1.5.0 |
| `fix:` / `perf:` / `refactor:` / anything else | patch — 1.4.2 → 1.4.3 |
| `feat!: …` or `BREAKING CHANGE:` in the body | major — 1.4.2 → 2.0.0 |
| only `docs:` `chore:` `ci:` `test:` `style:` | no release |

The build number is the CI run number (plus the optional `BUILD_NUMBER_OFFSET`
repository variable). The first release uses the version in `pubspec.yaml`.
A manual run (Actions → Release → Run workflow) can force patch/minor/major.

## Pipeline
1. **Checks** — format, analyze, unit/widget tests. PRs also run every
   integration test on an iPhone simulator (macOS runner, full Liquid Glass)
   and build a debug Android APK. Android flows aren't run in CI: the
   GitHub-hosted emulator has no GPU and went offline at the end of every
   app run, losing the results. Run them on a phone or local emulator when
   a change is Android-specific.
   The iOS integration job is the slow one, so it runs only when the PR
   changes something the app is built from (`lib/`, `ios/`,
   `integration_test/`, `assets/`, `env/`, pubspec, `.fvmrc`, `ci.yml`,
   `.github/actions/`);
   otherwise it is skipped (a skipped job counts as passed). It caches Swift
   packages, DerivedData and `build/ios` (`actions/cache` v6.1.0, checked
   2026-11-01; saved after green runs only), so later builds are
   incremental.
   Every job sets up Flutter through one shared action,
   `.github/actions/setup-flutter`: the version from `.fvmrc`, the SDK and
   pub packages cached (`subosito/flutter-action` v2.23.0), and for Android
   Java 17. PR builds also cache Gradle (`actions/setup-java` v6.1.0
   `cache: gradle`, checked 2026-11-01). Release and staging builds don't
   (see `docs/security.md` → "CI and secrets"). Change caching or versions in
   that one file; it reaches other projects through `kit_sync.sh`.
2. **Android** — signed release AAB (prod) → Play track `PLAY_TRACK`
   (default `internal`), rolled out to testers at once (like TestFlight).
3. **iOS** — signing files fetched from App Store Connect with the API key →
   IPA → App Store Connect / TestFlight.
   Then **Apple accepted the iOS build** (`scripts/check_ios_build.sh`)
   waits up to 45 minutes for Apple's own check of the upload and fails if
   the build was rejected or never appears. The reason is only in App Store
   Connect → TestFlight → Build Uploads. Common one: 90683, a plugin's code
   can use photos, camera… and `Info.plist` has no purpose string for it
   (add it there and in both `InfoPlist.strings`).
   Apple's warning 90725: from April 2027 uploads need Xcode 27 (seen
   2026-12-28); raise the minimum in the "Xcode 26 or newer" steps before.
4. **GitHub release** — tag `vX.Y.Z` with generated notes.

## After the stores approve
**Optional updates announce themselves.** Every day **Announce update**
checks the stores (`scripts/store_live.sh`): once a version is fully live
on Google Play (production track, status *completed* — a staged rollout
doesn't count) **and** on the App Store (Apple's public lookup), it writes
it to `app_versions` as an optional update, with the store "What's new"
texts of that release (`store/android/<locale>/changelogs/default.txt`;
English falls back to the commits, Arabic to the English text). Only a
version newer than what the app already announces is written, so a notice
you made by hand is never overwritten. It needs `PLAY_SERVICE_ACCOUNT_JSON`
(Codemagic apps: add it to the GitHub secrets too) plus the backend
credentials; without them the run only warns. Repository variables:
`AUTO_ANNOUNCE=false` turns it off, `APP_STORE_COUNTRY` (default `us`) is
the storefront to look the app up in, `ENABLE_ANDROID` / `ENABLE_IOS=false`
leave a store out. Apple's lookup can lag a few hours, so the notice may
come a day after the release.

**By hand / forced:** Actions → **Announce update** → type `optional` or
`force`. A forced update is never automatic. It writes the version +
"What's new" (your text, else the store texts of that release, else its
commits) to `app_versions`; the app shows an optional update as a sheet
("Update" / "Later") and a forced one as a full screen with "Update" only.
Credentials: [backend.md](backend.md) → "CI credentials".

## Social posts
`.github/workflows/social.yml` announces updates on LinkedIn, the Facebook
Page, Instagram, YouTube and TikTok — and, once you add them to
`SOCIAL_PLATFORMS`, Threads, Bluesky, Telegram and X — through
[3shmawi/social-publisher](https://github.com/3shmawi/social-publisher)
(pinned to v1.6.0; its `docs/` have the step-by-step setup per platform). A version is
written per platform in English and Arabic, you approve, then each platform
posts on its own; one failing doesn't stop the others.

- **Who writes:** Claude, on your Claude Pro/Max plan, when the
  `CLAUDE_CODE_OAUTH_TOKEN` secret is set (run `claude setup-token` once a
  year; no API credit needed). Without it, fixed templates write the posts
  from `store/android/<lang>/changelogs/default.txt` (keep it filled in for
  each release, in both languages) and the `SOCIAL_HASHTAGS` variable
  (default `Flutter,MobileApps`).

- **When:** after every store release (GitHub Actions: `release.yml` starts
  it, since a release created by the workflow's token starts no other
  workflow; Codemagic: the `v*` tag it pushes), when you publish a GitHub
  Release by hand, every two weeks with the changes since the last post, or
  Actions → **Social posts** → Run workflow.
- **Turn it on:** create the environment **`social`** (Settings →
  Environments) with yourself as required reviewer, add the secrets (table
  below), set the repo variable `SOCIAL_ENABLED=true`, then run it by hand
  with `dry_run` ticked and read the posts in the job summary.
- **Go live:** set `SOCIAL_LIVE=true`. Release and schedule runs then stop at
  **Approve posts**; approve once the version is live in the stores
  (approval waits up to 30 days). Until then they're dry runs.
- **Never twice:** posted updates are tagged `social/posted/<tag>/<platform>`;
  `force` posts again. Internal-only updates (chore, ci, refactor…) and notes
  containing `[skip social]` are skipped.
- **Video:** a `*.mp4` release asset or `marketing/videos/v<version>.mp4`
  (e.g. the Demo video output) goes to YouTube, Facebook, LinkedIn, Instagram
  (a Reel) and TikTok; none → Instagram, YouTube and TikTok are skipped. YouTube keeps API uploads private until the Google Cloud project
  passes YouTube's audit; then set `SOCIAL_YOUTUBE_AUDITED=true` and
  `SOCIAL_YOUTUBE_PRIVACY=public`.
- **Optional variables:** `APP_STORE_URL` (once the app is on the App
  Store), `PLAY_STORE_URL`, `SOCIAL_WEBSITE_URL`, `SOCIAL_LANGUAGES`
  (default `en,ar`), `SOCIAL_LINKEDIN_AS` (`person`, `organization`,
  default `both`), `SOCIAL_PLATFORMS` (default `facebook,instagram,linkedin,youtube,tiktok`),
  `SOCIAL_TIKTOK_TOKEN_REPOS` (below), `SOCIAL_X_LINKS` (`false` leaves
  the link out of X posts — X bills a post with a link much more),
  `SOCIAL_POST_AT` + `SOCIAL_POST_TIMEZONE` (post at e.g. `18:00`
  `Africa/Cairo` after approval; `SOCIAL_POST_AT_OVERRIDES` like
  `linkedin=09:00`), `APP_STORE_PROVIDER_TOKEN` (App Analytics campaign
  tags on App Store links; other links get `utm_source=<platform>`
  automatically), `SOCIAL_THREADS_TOKEN_REPOS`, `SOCIAL_X_INSIGHTS`.
- **More platforms (opt-in):** Threads, Bluesky, Telegram (your channel,
  through a bot) and X (pay-per-use API). Put their secrets in
  `shared.env` (`tool/setup_secrets.sh` uploads them) and add the names to
  `SOCIAL_PLATFORMS`, e.g. `facebook,instagram,linkedin,youtube,tiktok,threads,bluesky`.
- **No video?** Release images (`*.png`/`*.jpg` assets, up to 10, or
  `marketing/images/v<version>/`) become an Instagram image or carousel and
  a LinkedIn image post; each image's alt text is its asset label (or a
  `.txt` next to it). A video that a platform wouldn't take (HEVC, 120 fps,
  odd size) is re-encoded automatically. YouTube also takes a `*thumb*`
  image as the thumbnail and `*.en.srt` / `*.ar.srt` as captions.
- **Weekly credential check:** `social-health.yml` checks every platform's
  token on Mondays and keeps an issue (label `social-credentials`) open while
  one would fail — fix it before the next release. It also refreshes the
  Threads token.
- **Insights:** `social-insights.yml` reports each post's views, likes,
  comments and shares 7 days after it went out (Actions → Social insights →
  the run summary). Instagram needs `instagram_manage_insights` on the Page
  token; YouTube captions need a token made with the current
  `get-youtube-token.ts`.
- **TikTok:** the video lands in your TikTok **inbox as a draft**; open
  TikTok, add a sound and the suggested caption (in the run summary), post.
  TikTok replaces the refresh token on every run, and the workflow saves the
  new one back to `TIKTOK_REFRESH_TOKEN` with `SOCIAL_SECRETS_TOKEN` (without
  it the TikTok job is skipped). So put `TIKTOK_REFRESH_TOKEN` in
  `shared.env` only for the first `tool/setup_secrets.sh`, then delete its
  value there (an empty value doesn't overwrite the secret). Several apps on
  one TikTok account: set `SOCIAL_TIKTOK_TOKEN_REPOS` to all of them
  (`owner/app1,owner/app2`) in each, and give `SOCIAL_SECRETS_TOKEN` access to
  all of them. Setup: social-publisher README → "3b. TikTok".

## Staging builds
Push to `develop` → `staging.yml`:
- **Android** — signed APK attached to a `staging-…` pre-release (last 3
  kept), and a signed AAB uploaded to the Play track `PLAY_STAGING_TRACK`
  (default `internal`) of the separate staging app `com.mohager.hekayetna.stg`
  (installs next to the store app).
- **iOS** — TestFlight of `com.mohager.hekayetna.stg`.

Uses `ENV_STAGING_JSON` and the same keystore and `PLAY_SERVICE_ACCOUNT_JSON`
as prod. One-time setup for the Play upload:
1. Play Console → **Create app** with package `com.mohager.hekayetna.stg`.
2. Play Console → **Users and permissions** → give the Play service account
   release access to that app too.
3. Upload its first AAB by hand (Google only accepts API uploads after
   that): the first run fails and keeps it as the
   `play-staging-aab-for-manual-upload` artifact → Test and release →
   Internal testing → create release → upload it → roll out. Add your
   testers to the internal testing list.

Without `PLAY_SERVICE_ACCOUNT_JSON` the Play step is skipped (APK only).
`ENABLE_PLAY_STAGING=false` turns it off.

## Backend deploys
Changes under `supabase/` merged to `main` are deployed by the backend's
workflow; PRs touching it run the access-rules tests first. What is
deployed and the secrets it needs: [backend.md](backend.md) → "Deploys".

## Email sign-in codes (spec 16, flag `email_code`)
The app asks the person to type a 6-digit code from the mail. The code is in
the mail only when the templates contain `{{ .Token }}`. `supabase db push`
(the Backend deploy) does **not** send auth settings to the hosted project, so
the owner does this once in the Supabase dashboard (checked against the repo's
`supabase/config.toml` format, 25 Dec 2026; check Supabase's own email
template docs while doing it):
1. Authentication → Emails → Templates → **Magic Link**: paste
   `supabase/templates/magic_link.html`, subject
   `رمز الدخول · Your Hekayetna code`.
2. Same place → **Confirm signup**: paste
   `supabase/templates/confirmation.html`, subject
   `أكّد إيميلك · Confirm your email`. A new address gets this one, not Magic
   Link, so both are needed. Both keep the link, so password sign-up and the
   sign-in link work as before.
3. Authentication → Sign In / Providers → Email: **Email OTP length** = 6,
   expiration 3600 s.
4. Your own SMTP server (the built-in mailer is heavily rate-limited), and
   Authentication → Rate Limits to match.
5. Send a code to a new and to an existing address, sign in with each, then
   turn the PostHog flag `email_code` on.

Sign in with Apple and Google are not built: they need the owner's Apple
Services ID and key and Google OAuth clients first
(`scripts/add_module.sh auth=social`).

## Invite links and the website (spec 16, flag `join_links`)
`join_links` ("Paste your invite") is on for everyone; nothing to set up.
It is a kill switch: create it in PostHog set to **false** to hide paste
(it reaches only people who allowed usage data; the Invite page and its
messages stay as they are).

Until a domain exists the app shares the code (and `familystories://join/<code>`
in the QR code). To turn on https links, in this order:
1. Own the domain. Serve `website/` at its root with a rewrite `/j/*` →
   `/j.html` (status 200). GitHub Pages cannot rewrite: either use a host that
   can (Cloudflare Pages, Netlify) or also serve a copy of `j.html` as
   `404.html` (the link then works but answers 404).
2. Send these headers if the host allows: `Referrer-Policy: no-referrer`,
   `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`. The host's
   access logs will contain `/j/<code>`: keep them short or off.
3. In `website/j.html` put the two store addresses in `APP_STORE_URL` and
   `PLAY_STORE_URL` (marked `OWNER-PLACEHOLDER`; the buttons stay hidden while
   empty). The script's hash is in the page's Content-Security-Policy: update
   it (`test/security/invite_page_web_test.dart` prints the expected value
   when it fails).
4. Add the app links: deep_links.md → "https links".
5. Add `"LINK_HOST": "<domain>"` to `ENV_STAGING_JSON` / `ENV_PROD_JSON`
   (not a secret) and release. Placeholders such as `example.com` are ignored.

### Website
`.github/workflows/website.yml` deploys `website/` to GitHub Pages. The folder
holds `j.html` (invites), `privacy.html` and `terms.html` (no landing page
yet), and a merge deploys nothing until the repository variable `WEBSITE_DEPLOY` is `true`
(Settings → Secrets and variables → Actions → Variables). Running the workflow
by hand always deploys.

**Privacy and terms** (English and Arabic on one page; Google Play and Apple
rules read 2026-12-26). Before publishing, the owner:
1. Reads both pages. They promise things: answers and email deletion requests
   within 30 days, 60 days' notice before closing, accounts from age 13, and no
   opening of stories except for help, abuse, security or the law. A lawyer
   should check them, and the "Law" section names no country yet.
2. Checks that the name and contact email match the store listings.
3. Publishes, sets `_site` in `lib/core/legal/legal_links.dart` to the https
   address (Settings then shows both rows), and puts `…/privacy.html` in Play
   Console and App Store Connect, and `…/privacy.html#delete` as Play's account
   deletion address.

Change the page in the same PR as the behaviour it describes, in both
languages, with a new date: when Sentry, backups, push or a transcription
provider goes live (move it from "preparing" to the list above), and when the
app can delete a photo or a person. Editing the style or script changes its
hash in the page's Content-Security-Policy
(`test/security/legal_pages_test.dart`).

## Store listing
Texts and images in `store/`, uploaded by Actions → **Store listing**
(fastlane supply/deliver) — see `store/README.md`.
- **iOS:** the job writes a `Deliverfile` before `fastlane deliver`.
  Without one (and without a `./metadata` folder) deliver asks "Do you want
  to setup deliver?" and crashes in CI. It also passes
  `--ignore_language_directory_validation`, because `store/ios/` holds the
  `screenshots/` folder next to the locale folders.
  `store/ios/review_information/notes.txt` (App Review notes) must be
  filled: deliver reads the version's App Review Information while
  uploading and crashes with "No data" when the version has none; with the
  notes it creates it. Once a version has App Review Information, Apple
  refuses an update without the contact (name, email, phone), so the
  `Deliverfile` sends it from the `APP_REVIEW_*` secrets (read from the
  environment, never written to disk). Without those secrets the notes are
  skipped with a warning and the contact stays as set in App Store Connect.
- **Android:** the edit is saved with `--changes_not_sent_for_review true`
  (changes wait in Play Console → **Publishing overview** → **Send changes
  for review**), so the service account needs no production permission.
  The Play images (feature graphic, icon, tablet screenshots) are uploaded
  when `featureGraphic.png` exists.
- **What's new:** `store/ios/<locale>/release_notes.txt` and
  `store/android/<locale>/changelogs/default.txt` are uploaded too; on Play
  they go on the latest release of `PLAY_TRACK` (default `internal`). A
  track can hold several releases ("More than one release found"), so the
  job first reads the newest version code there
  (`google_play_track_version_codes`) and passes it to supply; it fails with
  a clear error when the track is empty. Run Store listing after the release
  build is on Play. On the App Store, What's new is skipped for the app's
  first version (Apple has no field for it on 1.0).
- **Play service account permissions** (Play Console → Users and
  permissions → the service account → App permissions, for the app and the
  `.stg` app), found with Azm's Store listing on 2026-11-15:
  - Release apps to testing tracks; Manage testing tracks and edit tester
    lists (the release and staging uploads).
  - **Manage store presence** (texts, images).
  - **Edit and delete draft apps**: needed while the app is still a draft
    (never published to production); without it the listing commit fails
    with "The caller does not have permission". It can't publish anything.
    After the first production release, check whether Store presence alone
    is enough and drop it.
  - Not needed: Admin, Release to production, financial data.

## Store requirements (check each year)
| Store | Requirement | Where it's handled |
|---|---|---|
| App Store | Built with **Xcode 26+** / iOS 26 SDK (since 28 Apr 2026) | iOS jobs pick the newest Xcode on the runner, or fail with a clear message |
| Google Play | New apps and updates target **Android 16 (API 36)** (since 31 Aug 2026) | `targetSdk = flutter.targetSdkVersion` (36 in Flutter 3.47) |
| App Store | **Privacy manifest** for the app and every SDK that collects data or uses a required-reason API | `ios/Runner/PrivacyInfo.xcprivacy` (in Runner's Resources; generated from the app's options — update it with App Store Connect → App Privacy when the app collects something new); SDKs ship their own. Check the merged report: Xcode → Archive → Generate Privacy Report |

Both stores raise these every year (Apple in spring, Google in August).
When a deadline is announced, update this table and the workflows in the
kit, then `scripts/kit_sync.sh` in each app.

## Kit sync
`.github/workflows/kit-sync.yml` runs every Monday (or Actions → Kit sync →
Run workflow) and compares this app with the latest flutter-project-kit
using `scripts/kit_sync.sh` (3-way merge, your changes are kept).

- **With `KIT_SYNC_TOKEN`**: it opens a `chore/kit-sync-…` PR with the
  kit's changes; if some files conflict it is a draft with `<<<<<<<`
  markers to resolve. A newer sync closes an older unmerged one. A kit
  version you closed on purpose is not re-opened.
- **Without it**: it opens (and keeps updating) a "Kit update available"
  issue, and you run `scripts/kit_sync.sh` by hand.

Why a token: GitHub's built-in token cannot change files in
`.github/workflows`, and PRs it opens do not start CI. Create a fine-grained
token for this repo only (Contents, Pull requests, Workflows: read & write),
put it in `KIT_SYNC_TOKEN` in `~/.app-secrets/shared.env` (or
`apps/<repo>/app.env`) and run `tool/setup_secrets.sh`, or
`gh secret set KIT_SYNC_TOKEN`. Also allow Actions to open PRs: repo
Settings → Actions → General → "Allow GitHub Actions to create and approve
pull requests".

Always review the PR: kit changes can add packages or change workflows.

## Transcripts (spec 10) — owner steps, in order
Nothing below has been done. Until then the feature stays inert.
1. Pick candidates and try them on real family recordings **only with the
   consent of the people recorded**. Compare Egyptian Arabic quality and
   timing.
2. Read each candidate's current terms: price per hour, retention, training
   use, data location, deletion, processor agreement. Write the choice and the
   date in `docs/designs/10-transcripts.md`; publish the privacy policy
   sentence (`features/transcripts.md`).
3. Add the adapter (`features/transcripts.md` → "Adding a provider"), merge.
4. Set the secrets in Supabase → Edge Functions → Secrets (not in GitHub or
   `env/*.json`): `TRANSCRIPTION_FUNCTION_SECRET` (random, 32+ characters),
   `TRANSCRIPTION_PROVIDER`, the adapter's key.
5. Set the budget `TRANSCRIPTION_MONTHLY_MINUTES`; also set a spending limit
   with the provider.
6. In the SQL editor:
   `update public.transcription_service set available = true, provider = '<name>', provider_name = '<shown to families>';`
7. Schedule a POST to `/functions/v1/transcribe-story` with the header
   `x-transcribe-secret` (for example Supabase Cron with `pg_net`, the secret
   in Vault). Check Supabase's current docs for this and for Edge Function time
   and memory limits against your longest story: **neither was verified** when
   this was written.
8. Turn the `transcripts` flag on for your own family first, then update the
   store forms.
To stop everything: `update public.transcription_service set available = false;`

## Crash reports and symbols (Sentry)
Nothing is sent until `SENTRY_DSN` is set. Checked 2026-12-25: Sentry's
auth-token and server-side scrubbing docs (their GitHub sources) and the
source of `sentry_flutter` 9.30.2 and `sentry_dart_plugin` 3.7.0. The Flutter
setup and symbol pages could not be fetched: check them while doing this.

Owner steps (once):
1. Create a Sentry account and a **Flutter** project. Choose the data region
   (EU or US) first: it can't be changed later.
2. Project settings → Security & Privacy: keep **Data Scrubber** on and turn
   on the setting that stops storing IP addresses.
3. Put the project's DSN in `env/prod.json` and `env/staging.json`
   (`SENTRY_DSN`; publishable), then update the `ENV_PROD_JSON` and
   `ENV_STAGING_JSON` secrets.
4. Create an **organization token** (Organization Settings → Developer
   Settings; its fixed scope `org:ci` covers releases and debug files) and set the secrets `SENTRY_AUTH_TOKEN`,
   `SENTRY_ORG`, `SENTRY_PROJECT` (slugs). `tool/setup_secrets.sh` can do
   steps 3–4 from `~/.app-secrets/shared.env`; creating the project that way
   needs a token with more scopes than the upload does.
5. EU organization: if the upload is refused, `sentry-cli` may need
   `SENTRY_URL=https://de.sentry.io` added to the upload steps (not verified).

Release builds are obfuscated; `scripts/upload_symbols.sh` sends the symbols
(Sentry Dart Plugin) after the store upload so stack traces stay readable.
Without the secrets it prints a notice and does nothing. It never fails the
release: if Sentry rejects the upload, the run shows a **Sentry symbols**
warning with Sentry's error, and the tag and GitHub release still happen.
Commit linking is off (`commits: false` under `sentry:` in `pubspec.yaml`);
turn it on only after connecting the Sentry GitHub integration. Staging
builds are not obfuscated and upload nothing.

The app was wired by hand (the kit repository was out of reach): the kit
should get this module (`add_module.sh monitoring=sentry` with the privacy
filter). `.project-kit.env` keeps `MONITORING=none` on purpose: `kit_sync.sh`
merges against the kit's files rendered from those answers, and `sentry`
would claim this code started from the kit's Sentry files.

## Push notifications (spec 17)

Built and inert: the database, the `notify` function and the app's side exist;
the app has no push SDK. Do these in order. Package versions read from the
pub.dev API on 2026-12-25; the Firebase, Apple and Supabase docs were **not
reachable** when this was written, so check each step against them.

1. **Firebase project** (no Analytics needed). Add an Android and an iOS app
   for each of `com.mohager.hekayetna` (prod), `.stg`, `.dev`
   (`flavorizr.yaml`), or one project per environment.
2. **APNs key**: Apple Developer → Keys → new key with APNs; upload the `.p8`
   with its key id and team id in Firebase → Project settings → Cloud
   Messaging. Never commit it. Turn on **Push Notifications** for the three
   app ids, then regenerate the provisioning profiles.
3. **Function secrets** (Supabase → Edge Functions → Secrets, or
   `supabase secrets set --env-file` with a file outside the repo, deleted
   afterwards):
   - `FCM_SERVICE_ACCOUNT`: the JSON of a service account that may only send
     messages (role "Firebase Cloud Messaging API Admin"), with the Cloud
     Messaging API (V1) enabled.
   - `NOTIFY_WEBHOOK_SECRET`: `openssl rand -hex 32`. Shorter than 32
     characters counts as not set.
4. **Deploy**: merging `supabase/` runs `supabase db push` (migration 0015)
   and deploys `notify`. Without the two secrets it answers 503 and does
   nothing. `supabase/config.toml` turns the platform's JWT check off for
   `notify` only: a webhook has no user, the secret header is the check.
5. **Database webhooks** (dashboard → Database → Webhooks), two of them, both
   on **Insert** only, type HTTP request, `POST
   https://<project-ref>.supabase.co/functions/v1/notify`, header
   `x-notify-secret: <NOTIFY_WEBHOOK_SECRET>` (plus `Content-Type:
   application/json`), timeout 10000 ms:
   - table `public.story_recipients`
   - table `public.family_memberships`
   The header's value is stored in the database as part of the webhook's
   trigger: it can be read by anyone with database access and appears in
   schema dumps, which is one reason backups are encrypted. It is not in a
   migration on purpose, so the secret stays out of git and a broken webhook
   can't come from a deploy.
6. **App adapter** (its own PR):
   - Check the latest `firebase_core` and `firebase_messaging` (5.3.0 and
     17.2.0 on 2026-12-25, Flutter 3.44+) and their minimum iOS and Android
     versions; pin them exactly; write the date here.
   - Initialise with `FirebaseOptions` from `env/<name>.json` (add empty keys
     to `env/example.json`). Don't commit `google-services.json` or
     `GoogleService-Info.plist`: `test/security/secrets_test.dart` allows
     Google keys only under `env/`. Empty values must keep `NoPushClient`.
   - Implement `PushClient` and return it from `pushClientProvider`:
     `isAvailable` true only with options; `init` asks no permission and
     turns automatic token creation off until `token()`; `token()` returns
     null without permission (on iOS wait for the APNs token); `foreground`
     = `onMessage`, `opened` = `onMessageOpenedApp`, `launchMessage` =
     `getInitialMessage`, all passing `message.data`; on iOS keep foreground
     presentation options off (the app shows its own message);
     `deleteToken` deletes the FCM token.
   - Android: create a notification channel with id `family`; the
     `ic_stat_reminder` icon as the default notification icon;
     `POST_NOTIFICATIONS` is already declared by the reminders.
   - iOS: entitlement `aps-environment` for every flavour and
     `UIBackgroundModes` → add `remote-notification`; `PrivacyInfo.xcprivacy`
     and App Privacy answers. Check that local reminder taps still work
     beside Firebase's notification delegate.
   - Background: the system shows the notification itself, so nothing is
     needed to be told. To fetch the story before the tap (the message
     carries `content-available`), add a top-level background handler that
     initialises the backend and local database and runs one sync; test that
     it can't run beside the app's own sync.
   - Update `test/security/push_test.dart` (it asserts there is no SDK yet).
7. **Check on two real phones** (one iOS, one Android): share a story, one
   notification per phone, tap from closed, sign out, nothing arrives.
8. Publish the privacy policy line (security.md → "Push notifications"),
   update Play "Data safety" (device identifiers, app functionality) and App
   Privacy, then turn on the `push` flag in PostHog.

## Backups
Weekly (Sundays 02:41 UTC) `backup.yml` runs `scripts/backup.sh`: database
dump plus both storage buckets, encrypted with
[age](https://github.com/FiloSottile/age), stored in Cloudflare R2. Until
every value below exists the run is green and says "Backup not set up".
Scheduled workflows run only from the default branch. What is stored and who
can read it: security.md → "Backups".

Checked 2026-12-25: Supabase "Backup and Restore using the CLI" and "S3
Authentication", Cloudflare R2 "Authentication" and "rclone" (read from the
docs' GitHub sources), age 1.4.0, rclone 1.76.1, Supabase CLI 2.120.0.

Layout: each stored file is uploaded once
(`files/<bucket>/<path>.<size>-<time>.age`), so a week costs only what is new.
Each run adds `runs/<id>/` with the encrypted dump, the list of files it saw
and its counts. Kept: 8 weekly and 6 monthly runs; a file goes when no kept
run lists it. A run stops, writing and deleting nothing, when a count
(stories, accounts, audio files, photos) fell to zero; if you deleted them on
purpose, run it by hand with **allow_fewer**.

### Owner steps (once)
1. **Key pair**, on your own computer: `age-keygen -o hekayetna-backup.key`
   (age 1.3 or newer makes a long `age1pq1…` public key; that is expected).
   Keep the file in your password manager **and** a second offline place.
   Lose it and every backup is unreadable. Never put it in GitHub.
2. **R2**: Cloudflare → R2 (needs a payment method) → create a private bucket,
   e.g. `hekayetna-backup`. R2 → Manage API Tokens → token with **Object Read
   & Write**, limited to that bucket only. Note the access key id, the secret
   and the endpoint `https://<account-id>.r2.cloudflarestorage.com` (with
   `.eu.` before `r2` for an EU-jurisdiction bucket). Recommended: a bucket
   lock rule of 30 days, so a stolen token can't erase recent backups.
3. **Supabase** → Storage → S3 configuration: enable it, create access keys,
   copy the endpoint (`https://<ref>.storage.supabase.co/storage/v1/s3`) and
   region.
4. **Database URL**: Connect → **Session pooler** (GitHub runners have no
   IPv6), **without the password**:
   `postgresql://postgres.<ref>@aws-<n>-<region>.pooler.supabase.com:5432/postgres`.
5. Repository → Settings → Secrets and variables → Actions:

| Name | Kind | Value |
|---|---|---|
| `BACKUP_DB_URL` | secret | session pooler URL without password |
| `SUPABASE_DB_PASSWORD` | secret | database password (already set for deploys) |
| `BACKUP_STORAGE_ENDPOINT` | secret | Supabase S3 endpoint |
| `BACKUP_STORAGE_REGION` | secret | Supabase S3 region |
| `BACKUP_STORAGE_ACCESS_KEY_ID` | secret | Supabase S3 access key |
| `BACKUP_STORAGE_SECRET_ACCESS_KEY` | secret | Supabase S3 secret key |
| `BACKUP_R2_ENDPOINT` | secret | R2 S3 endpoint |
| `BACKUP_R2_BUCKET` | secret | bucket name |
| `BACKUP_R2_ACCESS_KEY_ID` | secret | R2 token access key |
| `BACKUP_R2_SECRET_ACCESS_KEY` | secret | R2 token secret |
| `BACKUP_AGE_RECIPIENT` | **variable** | the `age1…` **public** key |

6. Actions → **Backup** → Run workflow, then run the restore drill.

The first run copies every file (timeout 2 h); a run cut short continues
where it stopped. GitHub turns schedules off in a repository with no activity
for 60 days: check monthly that the last run is recent.

### Restore drill — NOT YET RUN
Always into a **new, empty** Supabase project. Never restore over production.
Needs `age`, `rclone` 1.76+, `psql` 17, and your private key. Write down the
date and what went wrong the first time you run it.

1. Make a **new** project (same region). Keep its session pooler URL as
   `NEW_DB` and set up S3 access keys for it (rclone remote `new`). Set up an
   rclone remote `r2` with a **read-only** R2 token (`rclone config`, provider
   Cloudflare, `no_check_bucket = true`).
2. Fetch and unpack the newest run (`rclone lsf r2:hekayetna-backup/runs`):
```bash
B=r2:hekayetna-backup RUN=<id>
mkdir -p restore/db restore/out && cd restore
rclone copy "$B/runs/$RUN" .
age -d -i ~/hekayetna-backup.key db.tar.age | tar -x -C db
(cd db && shasum -a 256 -c SHA256SUMS)
```
3. Database (the official guide's command; see its notes if a `supabase_admin`
   or `cli_login_postgres` line is refused):
```bash
psql --single-transaction --variable ON_ERROR_STOP=1 \
  --file db/roles.sql --file db/schema.sql \
  --command 'SET session_replication_role = replica' \
  --file db/data.sql --dbname "$NEW_DB"
psql --single-transaction --variable ON_ERROR_STOP=1 \
  --file db/history_schema.sql --file db/history_data.sql --dbname "$NEW_DB"
```
4. The dump has no `auth` / `storage` schema objects. From the repository,
   put back the sign-up trigger and the storage policies:
```bash
awk '/^(drop|create) policy/{p=1} p; p && /;[[:space:]]*$/{p=0}' \
  <repo>/supabase/migrations/0005_family_storage.sql > policies.sql
psql -v ON_ERROR_STOP=1 -f policies.sql "$NEW_DB"
psql -v ON_ERROR_STOP=1 "$NEW_DB" -c 'drop trigger if exists on_auth_user_created on auth.users;
  create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();'
```
5. Files. Uploading can clear who owns a file, which the access rules use, so
   save the owners first:
```bash
psql "$NEW_DB" -c 'create table public.restore_owners as
  select bucket_id, name, owner, owner_id from storage.objects;'
while IFS= read -r key; do
  rel=${key#files/}; rel=${rel%.*.age}
  mkdir -p "out/$(dirname "$rel")"
  rclone cat "$B/$key" | age -d -i ~/hekayetna-backup.key > "out/$rel"
done < files.txt
rclone copy out/story-audio new:story-audio --include '*.m4a' \
  --header-upload 'Content-Type: audio/mp4'
rclone copy out/story-audio new:story-audio --exclude '*.m4a'
rclone copy out/family-photos new:family-photos
psql "$NEW_DB" -c 'update storage.objects o
  set owner = r.owner, owner_id = r.owner_id from public.restore_owners r
  where o.bucket_id = r.bucket_id and o.name = r.name;
  drop table public.restore_owners;'
```
6. Check: counts match `manifest.json`; point a **dev** build at the new
   project, sign in (passwords are kept, sessions are not), play a story, open
   a photo, delete a test story you added.
7. Not in the backup: Edge Functions and their secrets (deploy from the
   repo), Auth settings (email templates, SMTP, redirect URLs), `pg_cron`
   jobs. A real recovery also needs the new URL and key in `env/*.json`, CI
   secrets and a new app release.
8. Delete the drill project and `restore/` (it holds everything unencrypted).

## Pinned tools
Actions are pinned to commits and kept current by Dependabot. These tools
are pinned by hand — bump them here and in the kit together:

| Tool | Where | Version |
|---|---|---|
| Codemagic CLI (`codemagic-cli-tools`) | iOS release/staging jobs | 0.70.2 |
| fastlane | Store listing | 2.241.2 |
| zizmor | CI `security` job | 1.31.1 |
| Deno (npm `deno`, Edge Function tests) | CI `security` job | 2.9.10 |
| gitleaks | CI `security` job | v8.30.1 |
| OSV-Scanner | CI `security` job | v2.7.0 |
| Supabase CLI | Supabase workflows, CI RLS tests | 2.120.0 |
| firebase-tools | Firebase deploy, `firebase/tests` | 15.37.0 |
| rclone | `scripts/backup_tools.sh` (with its SHA-256) | 1.76.1 |
| age | `scripts/backup_tools.sh` (with its SHA-256) | 1.4.0 |
| Supabase CLI for backups | `scripts/backup_tools.sh` (with its SHA-256) | 2.120.0 |
| `sentry_dart_plugin` | `pubspec.yaml` | 3.7.0 |
| Flutter | `.fvmrc` (all workflows) | 3.47.9 |
| Gradle / AGP / Kotlin | `android/gradle/wrapper/gradle-wrapper.properties`, `android/settings.gradle.kts`. Flutter 3.47 needs at least Gradle 8.14, AGP 8.11.1 and Kotlin 2.2.20. AGP 9 needs the new DSL migration | 8.14.8 / 8.13.2 / 2.3.20 |
| EGM plugin (`google/elephant-goldfish-model`) | `.claude/settings.json` (`ref`), design reviews | v0.1.1 |

## One-time setup
- Create the app in Play Console and App Store Connect (bundle id
  `com.mohager.hekayetna`).
- Google Play only accepts API uploads after the **first AAB is uploaded
  manually**. Build it once: `flutter build appbundle --flavor prod --dart-define-from-file=env/prod.json`.
- Roll that first release out by hand (Test and release → Internal testing →
  Roll out). From then on every release reaches internal testers on its own,
  like TestFlight: no draft, nothing to click. If Play still treats the app
  as a draft, `release.yml` uploads that build as a draft and says so in the
  run summary; rolling it out once ends that.
- Secrets: see the section for your CI below.

### GitHub Actions secrets
On your Mac, inside the clone: `tool/setup_secrets.sh` (`--dry-run` first to
preview). Shared values come from `~/.app-secrets/shared.env`; this app's
Android upload keystore is generated once into
`~/.app-secrets/apps/family_stories/` with a random password and the
alias `<repo>-upload` (not a common word: GitHub stars out a secret's text
in every log) — **back that folder up**, Play needs the same key for every
update. Each upload to GitHub is tried up to 4 times, so a network blip
doesn't stop the run halfway; re-running the script is always safe.

| Secret | Content |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | this app's upload keystore, base64 |
| `ANDROID_KEY_ALIAS`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD` | keystore credentials |
| `PLAY_SERVICE_ACCOUNT_JSON` | Google Play service-account JSON |
| `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8_BASE64` | App Store Connect API key |
| `IOS_CERTIFICATE_P12_BASE64`, `IOS_CERTIFICATE_PASSWORD` | your Apple Distribution certificate (.p12) |
| `APPLE_TEAM_ID` | Team ID |
| `ENV_PROD_JSON` | contents of `env/prod.json` (re-upload after changing a key; the release run warns about empty keys — `scripts/check_env.sh`) |
| `KIT_SYNC_TOKEN` | optional, see "Kit sync" below |
| `APP_REVIEW_FIRST_NAME`, `APP_REVIEW_LAST_NAME`, `APP_REVIEW_EMAIL`, `APP_REVIEW_PHONE` | App Review contact for Store listing (phone as `+<country> …`); without them the review notes aren't uploaded |
| `CLAUDE_CODE_OAUTH_TOKEN` | Social posts: Claude writes them on your Pro/Max plan (`claude setup-token`, valid a year); without it, templates write them |
| `FB_PAGE_ID`, `FB_PAGE_TOKEN` | Social posts: Facebook Page (long-lived Page token; for Instagram it also needs `instagram_basic` and `instagram_content_publish`) |
| `IG_USER_ID` | Social posts: Instagram professional account linked to the Page (Reels) |
| `LINKEDIN_TOKEN`, `LINKEDIN_AUTHOR_URN`, `LINKEDIN_ORG_URN` | Social posts: LinkedIn as you and/or the company page |
| `LINKEDIN_CLIENT_ID`, `LINKEDIN_CLIENT_SECRET`, `LINKEDIN_REFRESH_TOKEN` | Social posts: LinkedIn token expiry check and automatic refresh (optional) |
| `YT_CLIENT_ID`, `YT_CLIENT_SECRET`, `YT_REFRESH_TOKEN` | Social posts: YouTube upload |
| `TIKTOK_CLIENT_KEY`, `TIKTOK_CLIENT_SECRET`, `TIKTOK_REFRESH_TOKEN` | Social posts: TikTok inbox draft (the workflow keeps the refresh token current) |
| `SOCIAL_SECRETS_TOKEN` | Social posts: fine-grained GitHub token (app repos, *Secrets: read and write*) that saves TikTok's rotated refresh token |

A store whose secrets are missing is skipped (with a warning), not failed.
iOS signing imports your .p12 and lets App Store Connect create/refresh the
provisioning profile with the API key — no new certificate is created.

Repository variables: `PLAY_TRACK` (default `internal`), `PLAY_RELEASE_STATUS`
(default `completed`; `draft` is ignored on testing tracks and only holds
back the `production` track), optional
`ENABLE_ANDROID=false` / `ENABLE_IOS=false`, `BUILD_NUMBER_OFFSET`.
Staging (Play): `PLAY_STAGING_TRACK` (default `internal`),
`PLAY_STAGING_RELEASE_STATUS` (default `completed`), `ENABLE_PLAY_STAGING=false`
to skip it.

### Codemagic
Fully automated through the Codemagic API — nothing to click in the UI:
1. Once: connect GitHub to your **personal** Codemagic account and put
   `CODEMAGIC_API_TOKEN` (Settings → Integrations → Codemagic API) in
   `~/.app-secrets/shared.env`. Leave `CODEMAGIC_TEAM_ID` empty: the free
   plan (500 macOS M2 minutes/month) only covers personal accounts.
   Budget: a release (Android + iOS) is roughly 20–35 minutes, a PR check
   5–10, so about 10–15 releases a month fit in the free minutes.
2. Per app: `tool/setup_secrets.sh` adds the repo to Codemagic (if needed) and
   writes the same secrets as above as **secure variables** in the group
   `family_stories_secrets`. Re-running replaces the values.
3. `codemagic.yaml` signs Android from `ANDROID_KEYSTORE_BASE64` and iOS from
   your `.p12` + App Store Connect key (same commands as GitHub Actions),
   uploads to Play (`submit_as_draft: false`: testers get it at once) and to
   App Store Connect, and tags the release with `RELEASE_TOKEN`.

## Android signing locally (optional)
Create `android/key.properties` (git-ignored):
```
storeFile=/absolute/path/upload-keystore.jks
storePassword=…
keyAlias=<the ANDROID_KEY_ALIAS in ~/.app-secrets/apps/family_stories/app.env>
keyPassword=…
```
Without it, release builds fall back to debug signing.
