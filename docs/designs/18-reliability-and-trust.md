# Spec 18 · Reliability and trust: know when it breaks, never lose a story

Status: ready for review · parts need owner setup (Sentry account, backup target) · can run in parallel with 13–17
PR title: `feat: crash reporting, storage clean-up, backups and "download our stories"`
Branch: `feat/18-reliability` · Depends on: 12 · Flag: none (export behind `export_archive`)

## Why

"Users can depend on it" needs three things the app doesn't have: we see
crashes and failed sends before families tell us; storage doesn't fill with
orphans; and the family's recordings exist in more than one place, with a
way for them to take everything home.

## Scope

### 1. Monitoring (owner: create a Sentry project; the DSN is publishable)

- `scripts/add_module.sh` has no monitoring module (checked 2026-12-05;
  modules: auth, paywall, push, onboarding, api). The kit already renders
  Sentry for new apps (`MONITORING=sentry`): add a `monitoring=sentry`
  module **in the kit** first (CLAUDE.md: improve shared things in the
  kit), then run it here; set `MONITORING=sentry` in `.project-kit.env`.
- Privacy: `sendDefaultPii: false`; a `beforeSend` that drops request bodies,
  breadcrumbs with text input, file paths and anything that looks like a
  name; no session replay; no audio. Only errors the kit already reports
  (real bugs, not outages: kit 2026-12 `isOutage`).
- Performance traces only for: app start, first Home frame from the local
  database, sync run, send pipeline stages. Sample 20 %.
- Symbols uploaded by CI (`scripts/upload_symbols.sh`), the auth token a CI
  secret only.

### 2. Orphan janitor (required before production, `database-design.md`)

- Migration + scheduled job (`pg_cron`, daily): storage objects under
  `story-audio/` and `family-photos/` older than 24 h with no matching
  story/photo row are deleted (service role function; dry-run mode logs
  counts first). pgTAP for the selection function.
- Uploads that the queue (spec 13) is still working on are younger than 24 h
  or have a pending job; the job re-uploads if its object disappeared.

> **Built 2026-12-24 (first half):** `0014_orphan_media.sql` lists and counts
> only, by hand, with a 7-day grace so late sends are safe. The daily job and
> the deleting wait for the owner to see the counts (docs/features/database-design.md).

### 3. Backups (owner decision D1)

Supabase database backups don't include Storage files. Proposal: a weekly
GitHub Actions job (`backup.yml`) that mirrors both buckets and a logical
database dump to an encrypted bucket in a second provider (Cloudflare R2 or
Backblaze B2), secrets through `env:` only, zizmor-clean, retention 8
weekly + 6 monthly; a restore drill documented in `docs/release.md` and run
once. Database point-in-time recovery depends on the Supabase plan.

### 4. "Download our stories" (export)

Settings → **Download our stories**: builds on the phone a ZIP of every
story the user can hear (audio files from the cache, downloading what's
missing on Wi-Fi), `stories.json` (titles, narrators, people, dates,
topics, who recorded) and a short README in the user's language; then the
share sheet. Only what the user can access; nothing extra goes to the
server.

### 5. Health targets (reviewed monthly from analytics + Sentry)

| Measure | Target |
|---|---|
| Crash-free sessions | ≥ 99.8 % |
| Stories sent successfully within 1 hour of Send | ≥ 99.5 % |
| Home first frame from local data (p90, mid Android) | < 300 ms after launch frame |
| A 10-minute story from Send to visible for family (4G, p50) | < 15 s |

> **Built 2026-12-24 (section 4, AC-4):** flag `export_archive`
> ([docs/features/export.md](../features/export.md)). Deviations and limits:
> missing recordings are downloaded with a foreground HTTP request, not the
> background downloader, so the app has to stay open; "Try again" downloads
> again what the phone doesn't keep; a story removed meanwhile is named as
> missing; no photos in the file; not run on a device yet. Sentry (§1),
> backups (§3) and the health targets (§5) are not part of this.

> **Built 2026-12-25 (§1 and §3, AC-1 and AC-3), not yet live:** no Sentry
> project, R2 bucket or secrets exist, so nothing has run against a real
> service and no iOS or Android build was made with the SDK here.
> Deviations: wired in this repository, not the kit (out of reach);
> `.project-kit.env` keeps `MONITORING=none`. `sentry_flutter` 9.30.2, not
> 10.x (10.x needs iOS 15, the app supports iOS 14); it brings
> `path_provider_android` back to 2.2.23 and `jni` to 0.14.2. Exception
> messages are replaced, not filtered; native crashes skip the filter
> ([security.md](../security.md)). `send_upload` times the hand-over to the
> system uploader, not the transfer; `home_first_frame` only on the new Home;
> traces need the usage-data consent. Backups store each file once and keep
> per-run file lists. The restore drill is written and **not yet run**.

## Acceptance criteria

- **AC-1** Sentry wired with the privacy rules (unit test on `beforeSend`
  scrubbing); symbols uploaded in CI.
- **AC-2** Janitor function + pgTAP; dry run logs counts.
- **AC-3** Backup workflow (if D1 = yes) passes zizmor and the workflow
  secrets test; a restore drill is written down.
- **AC-4** Export builds a ZIP with the right files for the user's access
  only (unit test with a fake cache).
- **AC-5** Docs: security.md (monitoring data, backups), release.md
  (Sentry and backup setup), privacy policy (crash reports).

## Owner decisions

- **D1 Backups** to a second provider (default: yes, R2) · Supabase only.
- **D2 Sentry** (default: yes) · keep monitoring off.
