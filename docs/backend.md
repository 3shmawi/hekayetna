# Backend — Supabase

Postgres with row-level security (RLS), Auth, Storage and Edge Functions.
The app talks to it through `lib/core/backend/backend.dart` (`Backend.client`),
only from feature `data/` sources. Errors are mapped to `AppFailure` in
`lib/core/backend/backend_errors.dart`.

## Env keys (`env/<name>.json`)
| Key | Where to find it |
|---|---|
| `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` | Filled by `tool/setup_secrets.sh` when `SUPABASE_ADMIN_TOKEN` + `SUPABASE_ORG` are set (it creates the project); by hand: Supabase → Project settings → API Keys (`sb_publishable_…`) |

The publishable key is safe in the app *only because* every table has RLS.

## Credentials
| Name | Where it lives | Used by |
|---|---|---|
| `SUPABASE_ADMIN_TOKEN`, `SUPABASE_ORG` | `~/.app-secrets/shared.env` — never leaves your Mac | `tool/supabase_project.py` creates the project |
| `SUPABASE_ACCESS_TOKEN` | shared.env → GitHub secret | Supabase deploy (`supabase link` / `db push`) |
| `SUPABASE_DB_PASSWORD` | apps/<repo>/app.env → GitHub secret | Supabase deploy |
| `SUPABASE_SECRET_KEY` (`sb_secret_…`) | apps/<repo>/app.env → GitHub secret | Announce update, Reports check — never in `env/*.json` |

## Deploys
Changes under `supabase/` merged to `main` → `.github/workflows/supabase.yml`
runs `supabase db push` (migrations) and deploys Edge Functions (when
`supabase/functions/` exists). The project ref is read from `SUPABASE_URL` in
`ENV_PROD_JSON`. First time: Actions → **Supabase deploy** → Run workflow
(`gh workflow run supabase.yml`). By hand instead: run
`supabase/migrations/0001_app_versions.sql` in Supabase → SQL editor (or
`supabase db push`). Then fix the iOS `store_url` once the App Store id exists.
Keep migrations backward compatible: the live app keeps running while the
store review of the new version is pending.

**Keep-alive:** free Supabase projects pause after 7 days without activity.
`.github/workflows/supabase-keepalive.yml` pings the `app_versions` table every
3 days using `SUPABASE_URL` + `SUPABASE_PUBLISHABLE_KEY` from the
`ENV_PROD_JSON` secret (Actions → *Supabase keep-alive* → Run workflow to test
it). GitHub pauses scheduled workflows in repos with no commits for 60 days —
re-enable it from the Actions tab if that happens.

**Reports check:** `.github/workflows/reports-check.yml` fails once a day while
someone's report is open, so GitHub emails you: [safety](features/safety.md).

## Before inviting family: profile names (migration 0011)
Since migration 0003, every new profile took the part of the email address
before the `@` as its name, and the family member list shows names to the
whole family. Migration `0011_profile_names.sql` stops that for **new**
profiles (they get a name only when the person chooses one; the list shows
"Family member" until then). It deliberately does **not** rewrite existing
profile rows, and the pgTAP tests passing does not mean old rows are clean.

Conditional release check, for the project owner only:
- If this Supabase project has had sign-ups since migration 0003 was applied,
  look at the displayed names privately (Supabase dashboard, `profiles`
  table) and decide whether each one is intended before inviting family.
  Change any you do not want shown with the owner's own authority.
- If no one has signed up since 0003, there is nothing to fix.
No live profile was inspected and no name was cleared while building this
change; whether any real account is affected is unknown.

## Sync manifest (migration 0012)
The phone calls `sync_manifest(p_space)` to learn which rows it may see and
when each last changed, fetches only the differences and deletes the rest
(spec 12). It runs as the caller, so row-level security applies; `anon`
cannot execute it. Touch triggers write `updated_at` on the server — a new
synced table or join table needs them too, and a key in the manifest (the app
treats a missing key as an error, never as "no rows"). The migration is
additive; deploy it before `local_first` is turned on.

## Dates on a person (migration 0013)
`0013_person_dates.sql` (spec 09) adds `persons.birth_date`, `death_date`
(both `date`, nullable) and `show_mercy_line` (default `true`). It is
additive: old rows and old app versions keep working. A check keeps the date
of passing on or after the birthday. "Not in the future" (tomorrow is allowed
for time zones) is a trigger, because a `check` must not depend on
`current_date`: Postgres re-runs checks on restore. Deploy it before an app
build that saves persons, since the app now sends the three columns.
pgTAP: `supabase/tests/person_dates.test.sql`.

## Push (migration 0015, function `notify`)
`push_tokens` (a member's own rows; written only through
`register_push_token` / `unregister_push_token`, at most 10 a member) and
`push_sent` (server only: one message per kind, subject and recipient).
`supabase/functions/notify/` is called by two database webhooks set up by
hand and answers 503 until its secrets exist: release.md → "Push
notifications". No trigger calls it, so it can never break sharing.
pgTAP: `supabase/tests/push_tokens.test.sql`; function tests:
`deno test --no-remote supabase/functions/notify/`.

## Transcripts (migration 0016, function `transcribe-story`)
Inert until a provider is added: see
[features/transcripts.md](features/transcripts.md) and
[release.md](release.md) → "Transcripts". Function secrets:
`TRANSCRIPTION_FUNCTION_SECRET` (at least 32 characters),
`TRANSCRIPTION_PROVIDER`, `TRANSCRIPTION_MONTHLY_MINUTES` (missing or 0 =
nothing runs), optional `TRANSCRIPTION_LANGUAGE_HINT`, plus the adapter's own.
Its JWT check is off (`config.toml`); the secret header replaces it.
pgTAP: `supabase/tests/transcripts.test.sql`.

## Rules
- Every table has RLS enabled; schema changes go in a new file in
  `supabase/migrations/` (never edit an applied migration).
- Every new table gets `supabase/tests/<table>_rls.test.sql` (pgTAP) proving
  what `anon` and `authenticated` can and can't do. CI runs
  `supabase test db` when a PR touches `supabase/` (`supabase/config.toml`
  is committed, so this is on). Locally: `supabase db start && supabase test db`
  (needs Docker).
- Rows that belong to a person go with their account (`on delete cascade`);
  shared family data uses `on delete set null`. A foreign key to `profiles`
  or `auth.users` without one of these blocks account deletion.
- Server secrets live in Edge Function secrets / Vault, never in the app.
