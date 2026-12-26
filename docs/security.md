# Security

Security is tested, not assumed. Three layers run on every pull request.

## 1. App tests (`flutter test`, folder `test/security/`)
| Test | Guards against |
|---|---|
| `secrets_test.dart` | private keys, service-account JSON keys, Supabase secret/service-role keys, AWS/Stripe/GitHub/Google keys or hard-coded keystore passwords in `lib/`, `android/`, `ios/`, `website/`, `supabase/`, `firebase/`, `env/`, `api/`; non-empty `env/example.json`; `.gitignore` missing env/signing entries |
| `platform_config_test.dart` | cleartext HTTP, debuggable releases, extra exported Android activities, disabled iOS App Transport Security |
| `workflow_secrets_test.dart` | secrets pasted into CI scripts, a key written to a file without `scripts/mask_secrets.sh`, `set -x`, actions not pinned to a commit |
| `deep_link_test.dart` | crafted/unknown deep links crashing the app or reaching unexpected screens; open redirects via query parameters |
| `agent_driver_test.dart` | the Flutter Driver extension (agents tapping the app, `test_driver/agent_app.dart`) reaching a store build: nothing under `lib/` may import `flutter_driver` |

## 2. CI `security` job
- **gitleaks** — scans the whole git history for committed secrets.
- **OSV-Scanner** — checks `pubspec.lock` against known vulnerabilities.
- **zizmor** — audits `.github/workflows/`: actions pinned to a commit,
  read-only tokens unless a job needs more, no credentials left after
  checkout, no untrusted text run as shell code, no risky triggers.
- **Backend access-rules tests** — Supabase: `supabase test db` runs
  `supabase/tests/*.sql` (pgTAP) against a local database built from the
  migrations (enable once: `supabase init`, commit `supabase/config.toml`).
  Firebase: `firebase/tests` runs the Firestore + Storage rules against the
  emulators (`cd firebase/tests && npm ci && npm test`). Both run when a PR
  touches the backend folder.

## 3. Rules for new code (also in CLAUDE.md)
- New route → add hostile paths to `deep_link_test.dart`.
- New table / collection → access rules + tests (Supabase: RLS +
  `supabase/tests/<table>_rls.test.sql`; Firebase: `firestore.rules` + a case in
  `firebase/tests/`).
- New input → tests for empty, huge, injection-like and malformed values.
- Auth → signed-out redirect tests + "user A can't touch user B's data" rules tests.
- Only publishable values in the app. Server secrets live on the backend
  (Supabase Edge Function secrets / Vault; Firebase: Cloud Functions
  secrets in Secret Manager).

## 4. CI and secrets
Treat every CI log and artifact as public: in a public repo they are.
GitHub hides a secret only where its **exact stored text** appears; a key
decoded from base64 or read out of a JSON secret is different text and
would be printed in full by any tool that echoes it in an error.

- Secrets reach scripts through `env:` only, never `${{ secrets.X }}` inside
  `run:`.
- A key written to a file (`.p8`, `.pem`, a service-account `.json`) is
  passed to `./scripts/mask_secrets.sh` right after it's written, before any
  tool reads it.
- Never `set -x`, `curl -v` or "print the config to debug" in CI.
- Env files are checked by `./scripts/check_env.sh`, which prints key
  **names** only (empty / wrong kind), never values.
- `POSTHOG_PERSONAL_API_KEY` (scope `project:read`) stays in
  `~/.app-secrets/shared.env` on your Mac; it is never uploaded to CI or put
  in `env/*.json`. Only the project key (`phc_…`, publishable) goes there.
- A secret's value must not be a common word: GitHub stars out that text
  everywhere in every log. That's why new Android keystores use the alias
  `<repo>-upload`, not `upload` (which turned "Keep the AAB for a manual
  upload" into "… manual ***").
- Pass passwords through environment variables the tool reads, not as
  command-line arguments.
- Workflows start with `permissions: contents: read`; a job that must write
  asks for exactly that. `actions/checkout` uses
  `persist-credentials: false`.
- Third-party actions are pinned to a full commit SHA with a `# vX.Y.Z`
  comment (Dependabot updates both). Tools installed in CI are pinned to a
  version: Codemagic CLI, fastlane, zizmor, gitleaks, OSV-Scanner (see
  `docs/release.md` → "Pinned tools").
- Caches: release and staging builds (signed, uploaded to the stores) don't
  restore a Gradle cache, so a cache written by a PR run can't change what
  ships. Only PR / check jobs use `gradle-cache: 'true'` in
  `.github/actions/setup-flutter`. The repo's composite actions follow the
  same rules as workflows (pinned SHAs, zizmor, `workflow_secrets_test`).
- No `pull_request_target`. Anything a PR can control (titles, branch or
  file names, step outputs) goes through `env:` and is quoted.

## Monitoring: only real bugs
Monitoring (Sentry, or Clarity's `app_error`) receives bugs, not noise. In
the first apps made with the kit, nearly every Sentry crash and 504 came
from Google's test devices, and real phones sent only outages
(kit CHANGELOG, 2026-11-24).

- **Google's test devices** (`lib/core/device/test_device.dart`): Firebase
  Test Lab, which runs Google Play's pre-launch report on every release.
  x86_64 emulators (Android build `QKR1.191246.002`, a 288×448 screen, a
  real phone's name such as `OnePlus8Pro`). The system setting
  `firebase.test.lab` is `"true"` there (Firebase Test Lab docs);
  `TestDevice.detect()` asks `MainActivity` on the `app/device` channel at
  start. There, monitoring is not started (no native crash reports either)
  and analytics stays off.
- **Outages are not bugs** (`isOutage` in `core/network/app_failure.dart`):
  no network, a timeout, or a gateway or server that answered 502/503/504
  (`backendOutage` in `core/backend/backend_errors.dart`, `apiOutage` in
  `core/api/api_errors.dart`). `Monitoring.captureException` skips them and
  Sentry's `beforeSend` drops them, also the ones Sentry catches by itself.
  The app already shows offline or retries. A 500, a permission error or
  anything unexpected is still reported.
- A new error source (another SDK, a download library) whose "server down"
  errors aren't a `SocketException`/`TimeoutException`: add its 502/503/504
  to `backendOutage` (or `apiOutage`) with a test.

## What monitoring sends (spec 18)

Off until `SENTRY_DSN` is in the env file, and always off on Google's test
devices: then Sentry is never initialised and nothing is sent. The code is
`lib/core/monitoring/`; nothing else imports Sentry. Sentry Flutter docs and
SDK source read 2026-12-25 (9.30.2).

| Sent | Never sent |
|---|---|
| Error type, a fixed category with a backend or platform code (`server (23505)`), stack trace (function, `package:` file, line) | Exception messages, HTTP URLs, bodies or headers |
| Device model, OS, app version, environment | User, IP, device name, install hash, contexts not on the list |
| Screen changes by route name; app resumed / paused | Console output, taps, typed text, network or system breadcrumbs |
| Session start and end (crash-free rate) | Screenshots, view hierarchy, session replay, logs, metrics |
| With usage-data consent: 20 % of the traces below | Ids, titles or values on a trace |

- **Consent**: crash reports don't wait for the usage-data question (they
  hold no usage data, `core/privacy/consent.dart`). Traces say what the app
  was used for, so they are sampled only after "Allow".
- **Clean-up**: `SentryPrivacy` runs as `beforeSend`,
  `beforeSendTransaction` and `beforeBreadcrumb`; if it throws, the event is
  dropped. `Scrubber` removes URLs, tokens, emails, ids, invite codes, file
  paths, quoted text and Arabic text from the strings that remain. Tested
  with hostile input in `test/core/monitoring/`.
- **Limit — native crashes**: a crash in Kotlin, Java, Swift or Objective-C
  (and an Android ANR or iOS app hang) is written and sent by the native SDK
  and does **not** pass through `SentryPrivacy`. It has no automatic
  breadcrumbs (they are off) but can carry the native exception message, and
  the SDK may add a random installation id. Turn on Sentry's server-side
  data scrubbing and "Prevent storing of IP addresses" (release.md).
- **Traces**: `app_start` (Dart start to first frame, not the native launch),
  `home_first_frame` (start to Home showing stories from the phone's
  database; new Home only), `sync_run`, `send_prepare`, `send_upload` (hands
  the file to the system uploader, not the transfer itself), `send_verify`,
  `send_save_row`.

## Backups (spec 18)

`.github/workflows/backup.yml` + `scripts/backup.sh`, weekly; does nothing
until every secret exists. Setup and restore: release.md → "Backups".

- **Flow**: Supabase (database dump with the CLI; both buckets listed and
  read over its S3 endpoint) → the runner → `age` encryption → Cloudflare R2.
  Nothing unencrypted leaves the runner, and no artifact is uploaded.
- **What is in it**: accounts (emails, password hashes), profiles, family
  data, every recording and photo.
- **Keys**: CI has only the `age` **public** key. The private key stays with
  the owner; without it the backup can't be read by anyone, the owner
  included.
- **Readable in R2 without the key**: file paths (random ids), sizes and
  dates, and each run's counts (`manifest.json`, `files.txt`).
- **Credentials**: Supabase has no read-only S3 key — its S3 access keys
  have full access to every bucket and bypass row level security; the script
  only lists and reads with it. The database password is the project's main
  one. Both live only in Actions secrets, passed through `env:`. The R2 token
  is limited to the one backup bucket (it must delete for retention, so a
  stolen token could delete backups; an R2 bucket lock prevents that).
- **The log is public**: counts and sizes only. Tool output goes to a file
  on the runner that is never printed.
- **Deleted data** (a story, an account) stays in the backup until the last
  run that saw it is pruned: up to about 6 months.

In the privacy policy (`website/privacy.html`, "Companies that help us"), listed
as not switched on yet: "If the app crashes, a report without your name, content or IP
address is sent to Sentry, our error-tracking provider. We keep encrypted
backups of your family's stories and account data with Cloudflare for up to
six months, including for a time after you delete them."

## Transcripts (spec 10)
No provider is configured, so no audio leaves the project. When one is:
- Three locks (service row, family owner's consent for that provider, adapter
  with secrets); "only me" and older stories only when their creator asks.
- Only the server writes words; reading follows `can_access_story`, search too.
- The audio path is written by the app, so the server sends a file only if it
  is in that story's own `space/creator/story/` folder. Keep this check: the
  service key can read every family's files.
- The function is public (no JWT) and guarded by a secret header compared in
  constant time. It never logs audio, words, titles, ids, paths, URLs or
  provider error text. Provider output is checked and bounded.
- The provider key lives only in Supabase function secrets.
- Words are kept on the phone in the app database (same protection and
  deletion as other rows) and are in the weekly backup.

## Data on the device (plan v2, ADR 0002)

From spec 12 (`local_first`) the phone keeps a copy of what the user can see,
so it works offline. Each later spec adds tests for its part.

Built (spec 12):

- **What is stored**: a drift (SQLite) database with the rows the server
  returned to this member (family name and invite codes, members, people,
  relationships, stories and their recipients, photo details), the outbox of
  unsent changes and listening positions. No tokens: the session stays with
  the Supabase client. Audio is in separate files (specs 13 and 14).
- **Whose it is**: bound to one member. Another member signing in wipes it
  before anything is read; leaving or being removed from the family empties
  it at the next sync.
- **Sign-out and account deletion** send what waits, then erase every table.
  A session that only expires leaves the data until the next sign-in
  (same member keeps it, another member wipes it).
- **Where**: `<app support>/local/` in the app sandbox. Excluded from backups:
  iOS `isExcludedFromBackup` on the directory (`AppDelegate.swift`), Android
  `res/xml/data_extraction_rules.xml` and `backup_rules.xml`. iOS file
  protection is the default, `completeUntilFirstUserAuthentication`. It is
  not separately encrypted.
- **Access loss**: the manifest sync deletes rows the server no longer
  returns. A revoked share disappears at the next sync.

Built (spec 13, flag `fast_send`):

- **Audio files** in `<app support>/audio/`: the member's own sent
  recordings, kept after sending. Removed with their story row, and all of
  them on sign-out, account deletion, another member signing in or loss of
  the family. Excluded from backups (iOS `isExcludedFromBackup`, Android
  both XML files). The send jobs are two more tables in the database above.
  Drafts stay on the phone on sign-out, as before.
- **Signed upload URLs** are created by the signed-in user, so the storage
  insert policies apply. A new one for every attempt. The URL carries a
  token: the app never logs it, stores it, or puts it in analytics or
  monitoring, and it does not switch on `background_downloader`'s task
  database (`trackTasks`).
- **The uploader's native store does hold the URL** while an upload runs:
  Android keeps the task in `databases/com.bbflight.background_downloader.db`
  (excluded from backups) and iOS in the URLSession task and Application
  Support. Android removes the entry when the task ends; a final update the
  app has not collected yet keeps the task until the next start. The token
  is good for one object path and expires after two hours.
- **New Android components** come with the package: a job service that only
  the system can bind (`BIND_JOB_SERVICE`), and a receiver and provider
  that are not exported.

Built (spec 14, flag `audio_cache`):

- **Downloaded stories** are files in the same `<app support>/audio/`
  directory: in the app sandbox, excluded from backups, iOS file protection
  `completeUntilFirstUserAuthentication`, not separately encrypted.
- **Only what the member may hear**: a file is registered only if its story
  row is still on the phone, checked in the same database transaction. A
  story that leaves the phone (revoked, deleted, other family) takes its
  file with it and cancels its download; sign-out cancels all of them and
  deletes the folder. A revoked share keeps playing from the phone until
  the next sync, which is longer than a signed URL's 15 minutes.
- **Signed download URLs** (15 minutes) are asked for right before each
  download. The app never logs, stores or reports them. As for uploads,
  `background_downloader`'s native store holds the URL while the task runs,
  and its task database stays off.
- Story ids name files only when they are plain (`[A-Za-z0-9_-]`); the file
  extension is taken from the path only if it is plain too.

Reminders (spec 15) are scheduled on the phone and all cancelled on sign-out,
account deletion, switching them off and elder mode. Android permissions used:
`POST_NOTIFICATIONS` (already in the manifest, asked at run time) and
`RECEIVE_BOOT_COMPLETED`; no exact-alarm permission; both plugin receivers are
`exported="false"` (tested).

Built (spec 18, flag `export_archive`, [export.md](features/export.md)):

- **The export is a plain ZIP**: every recording the member can hear, titles,
  descriptions, people and display names. It is not encrypted. Once shared it
  has **left the app's protection**: row level security, sign-out, revoking a
  share and account deletion no longer reach it. The page says so.
- It holds no user ids, emails, storage paths, signed URLs, invite codes or
  tokens (tested). Download URLs are never stored, logged or reported; errors
  from the download and the ZIP are not sent to monitoring as they are,
  because their text can hold a URL or a title.
- The app's copy stays in the cache directory (never backed up) and is
  removed as described in export.md, always at sign-out and account deletion.
  Android's share sheet makes a second copy in `cache/share_plus/`, removed
  the same way.

Planned (specs 17–18):

- **Notifications** show no names or titles on the lock screen unless the
  user turns names on (spec 15 D1); push payloads carry ids only (spec 17).
- **Push secrets** (Firebase service account) live only in Supabase
  function secrets (spec 17).

## Invites and sign-in codes (spec 16)
- The email code and address are never logged, sent to analytics or kept on
  the phone; the address is kept only in the sign-in screen's memory.
- An invite entered before signing in is kept on the phone
  (`join.pending_code` in preferences) for 24 hours at most, and dropped once
  used or cancelled and at sign-out. It is the code only.
- Pasted text is untrusted: `extractInviteCode` takes exactly one valid code
  or nothing (2,000 characters at most). Joining still needs a tap on the
  confirm screen or on Join. The clipboard is read only on a tap on Paste
  (Android); iOS has no button, only the field's own system menu.
- `website/j.html` loads nothing, sends nothing and allows only its own
  script and style by hash (`test/security/invite_page_web_test.dart`). The
  code is in the address, so the web host's access logs see it.

## Push notifications (spec 17)

Not live until the owner's setup (release.md → "Push notifications").

| Secret or data | Where it is | Never in |
|---|---|---|
| Firebase service-account key | function secret `FCM_SERVICE_ACCOUNT` | repo, CI, app, logs |
| Webhook secret | function secret `NOTIFY_WEBHOOK_SECRET`, and the two webhooks' header (in the database, so in its dumps) | repo, CI, app, logs |
| APNs `.p8` key | uploaded to Firebase | repo, CI, app |
| FCM access token | the function's memory, up to an hour | disk, logs |
| Phone push token, platform, language, names switch | `push_tokens` (own rows; deleted with the account), and on the phone | analytics, logs, crash reports |
| Message text (a name only if the phone asked for names; never a title) and `type`, `story_id` | through Google FCM and Apple APNs | analytics, logs |

- `notify` is reachable without a user session. It refuses everything without
  the secret header (compared in constant time), takes only ids from the
  body, re-reads every row and checks the access again.
- Clients can't insert or update `push_tokens`; they call
  `register_push_token`, which also moves a token from the account that used
  the phone before. Knowing a token is what allows that, so tokens are never
  shown or logged.
- A tapped payload can only name a story id in UUID form; no route or link
  is read from it.

In the privacy policy (`website/privacy.html`), listed as not switched on yet: "If you allow notifications, we
keep your phone's notification token, its language and your choice about
names, and send notices about new stories and new family members through
Google (Firebase Cloud Messaging) and Apple. A notice never includes a
story's title, and includes a name only if you turn that on."

## If a key leaks (log, chat, commit)
1. **Revoke or rotate it first**, then clean up. Logs can be copied in the
   minutes they are public.
2. Delete the logs: Actions → the run → ⋯ → **Delete all logs**.
3. Replace it everywhere it's used (`~/.app-secrets/shared.env` is shared by
   all your apps) and re-run `tool/setup_secrets.sh` in each app.

| Leaked | Do this |
|---|---|
| Apple Distribution certificate / .p12 | Create a new certificate first, export a new `.p12`, update secrets in every app, then revoke the old one (apps already on the store keep working) |
| App Store Connect API key (.p8) | App Store Connect → Users and Access → Integrations → revoke, create a new key |
| Play service-account JSON | Google Cloud → IAM → Service accounts → Keys → delete the key, create a new one |
| Android upload keystore | Play Console → App integrity → request an upload key reset |
| Supabase secret key / DB password / access token | Supabase dashboard → rotate it |
| Firebase CI service-account key (`FIREBASE_SERVICE_ACCOUNT_JSON`) | Google Cloud → IAM → Service accounts → `github-deploy` → Keys → delete it, then delete `apps/<repo>/firebase-deploy.json` and re-run `tool/setup_secrets.sh` (makes a new key) |
| Sentry auth token, GitHub token | Revoke in Sentry / GitHub settings, create a new one |

## If a scan fails
- Secret found → **rotate the key first**, then remove it from history.
- Vulnerable package → `flutter pub upgrade <package>`; if no fix exists,
  document the risk in `docs/decisions/`.
