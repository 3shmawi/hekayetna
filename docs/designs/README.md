# Designs

Approved specs for big features, one file per feature:
`docs/designs/<feature>.md`. Each one is drafted with `/egm:egm-draft`,
reviewed with `/egm:egm-review` and approved before any code is written
(`CLAUDE.md` → "Design before code for big features").

Keep a spec as the record of what was decided and why. When the feature
changes later, update its `docs/features/<feature>.md`; run
`/egm:egm-drift-report` to find docs that no longer match the code.

## Build plan (in order)

Start with [the implementation guide](00-implementation-guide.md); every
spec relies on it. One spec per pull request, in this order.

| # | Spec | Depends on | Notes |
|---|---|---|---|
| 01 | [Design foundation](01-design-foundation.md) | none | tokens, theme, shared widgets, tab bar |
| 02 | [Recording that survives anything](02-recording-recovery.md) | 01 | data-loss fix; platform settings |
| 03 | [Stories feed, story page, player](03-stories-and-player.md) | 01 | repositories move to `Result` |
| 04 | [Record screen and "who can listen"](04-record-and-share.md) | 01–03 | migration 0008 |
| 05 | [Family tree graph and person sheet](05-family-tree.md) | 01, 03 | migration 0009 |
| 06 | [Invite (WhatsApp, QR, code) and display names](06-invite-and-profile.md) | 01, 03 | migration 0010, new route |
| 07 | [Interview prompts](07-interview-prompts.md) | 01, 03, 04 | migration 0011 |
| 08 | [Elder mode](08-elder-mode.md) | 01–04, 07 | new route |
| 09 | [Remembrance](09-remembrance.md) | 01, 03, 05 | migration 0012 |
| 10 | [Transcripts](10-transcripts.md) | 01, 03 | built inert; **provider not chosen** |

Status on 2026-12-05: 01–07 merged; 08 and 09 not started; 10 blocked.
Spec 09's migration takes the next free number when it is built (0012 is
not reserved).

## Plan v2: an app families can depend on (2026-12-05)

The owner's bar: easy, good UI; recordings kept on the phone like a recorder
app; sending as fast as WhatsApp; reminders like Google Photos; private,
easy to share, invite and join, quick to find anything. The data-flow
change behind it is [ADR 0002 · local-first data and a fast media
pipeline](../decisions/0002-local-first-and-fast-media.md). Every new screen
follows the approved Home redesign (canvas
[Hekayetna · Home screen redesign](https://claude.ai/artifact/EpHi5JvSewHs3UH2aZjibY),
round 6).

| # | Spec | Depends on | Flag | Notes |
|---|---|---|---|---|
| 11 | [Home v2: the approved redesign](11-home-v2.md) | 01–07 | `home_v2` | **start here**; design approved, no backend change |
| 12 | [Local-first data and sync](12-local-first-data.md) | 11 | `local_first` | drift, `sync_manifest` migration; ADR 0002 approval first |
| 13 | [Send like WhatsApp](13-fast-send.md) | 12 | `fast_send` | AAC compression, background upload; owner decisions D1–D3 have defaults |
| 14 | [Listen anywhere (audio library)](14-offline-listening.md) | 12, 13 | `audio_cache` | cache, pins, Settings → Storage, lock-screen controls |
| 15 | [Memories and gentle reminders](15-memories-and-reminders.md) | 12, 14 (09) | `memories` | migration `person_dates`, local notifications |
| 16 | [Join in one tap, share with care, find fast](16-join-and-share.md) | 06, 12 | `join_links` | **needs a domain (D1) and sign-in choice (D2)** for parts 1–2 |
| 17 | [Push: a new story was shared with you](17-push-new-stories.md) | 12, 15 | `push` | built without a push SDK; **needs Firebase + APNs setup by the owner** |
| 18 | [Reliability and trust](18-reliability-and-trust.md) | 12 | `export_archive` | Sentry, orphan janitor, backups, export; can run beside 13–17 |
| 19 | [Safety, terms, and leaving cleanly](19-safety-and-leaving.md) | 04–06, 12 | none | store rules; migration `0017`, function `leave-family` |

08 (elder mode) and 09 (remembrance) still apply; build them after 14,
restyled with the v2 tokens. 09 is needed before spec 15's anniversaries.

Builder start message: [BUILDER_START.md](BUILDER_START.md).

These specs were written in Claude Code without the EGM plugin loaded (no
goldfish review); the owner reviews and approves each one by merging the PR
that adds it.
