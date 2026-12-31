# Plan: the full app (2026-12-30)

Status: designs and spec 20 approved by the owner on 2026-12-30. Each later spec is approved before it is built.

Most features in the plan are already built. What is left is mostly: bring the
older screens to the approved v2 look, switch on what is built but off in
production, and finish the parts that need an account or a decision from the
owner.

Designs: the approved canvas
[Home screen redesign](https://claude.ai/artifact/EpHi5JvSewHs3UH2aZjibY) and,
for screens it does not cover,
[Missing screens](https://claude.ai/artifact/AFan5RSkFLDzmPjibwXrfU).

## What people have in production today

"Off" is the code default: a flag the owner turned on in PostHog is on for
people who allowed usage data.

| Feature | Spec | Built | Production default |
|---|---|---|---|
| Home v2, local-first data, stories kept on the phone, questions to ask | 07, 11, 12, 14 | yes | on |
| Leave the family, report, terms | 19 | yes | on (no flag) |
| **Family map** | 05 | yes | **off** |
| Send in one tap | 13 | yes | off |
| Grouped search, share suggestion | 16 (3, 4) | yes | off |
| Memories and reminders | 15 | yes | off |
| Remembrance pages | 09 | yes | off, copy needs review |
| Elder mode | 08 | yes | off, copy needs review |
| Download our stories | 18 (4) | yes | off |
| Sign in with an email code | 16 (2) | yes | off, needs the Supabase email templates |
| Paste your invite | 16 (1) | partly | off |
| Links that open the app | 16 (1) | no | needs a domain |
| Apple and Google sign-in | 16 (2) | no | needs a decision and accounts |
| Push notifications | 17 | no push SDK yet | needs Firebase and APNs |
| Words of a story | 10 | inert | needs a provider and consent decisions |
| Crash reports, backups | 18 (1, 3) | no | needs Sentry and a backup target |

## Order

One spec, one pull request, merged with green checks before the next starts.
Each spec that switches a feature on changes the flag's default to on and keeps
the flag as a kill switch.

**A. The v2 look, and switching on what is built** (needs only design and copy approval)

| # | Spec | Switches on |
|---|---|---|
| 20 | [Family map v2](20-family-map-v2.md) | `family_tree_graph` |
| 21 | [Family pages](21-family-pages.md): people and members, invite, join | `join_links` (paste part) |
| 22 | [Listen](22-listen.md): story page, a person's page, remembrance | `remembrance` |
| 23 | Send and find: one-tap send, grouped search | `fast_send`, `share_and_search` |
| 24 | Settings, account, download our stories, memories | `export_archive`, `memories` |
| 25 | Starting: welcome, sign-in, recording is safe | `email_code` |
| 26 | Elder mode and questions to ask | `elder_mode` |

**B. Needs the owner first**

| # | Spec | The owner provides |
|---|---|---|
| 27 | Crash reports and backups | a Sentry project; a backup target (proposed: Cloudflare R2) |
| 28 | Links that open the app, and the website | a domain |
| 29 | Apple and Google sign-in | yes or no, then the provider accounts |
| 30 | Push notifications | a Firebase project and an APNs key |
| 31 | Words of a story | a provider and the four decisions in spec 10 |

27 is worth doing first in group B: until then a lost database has no second
copy that we control, and crashes on real phones are not reported.

## Rules for every spec

- Exact values come from the canvas; app sizes stay as they are after v0.22.0
  (button 50, bar and Record 60) where the two differ.
- Light and dark, Arabic and English, small phone to tablet, large text.
- Not done until it was tried on a real phone from TestFlight. Automated tests
  do not cover microphone, background audio or notifications there.
- The EGM review plugin was not loaded in this session, so these specs had no
  independent review.
