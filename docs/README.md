# Family Stories — documentation

Start with [`../CLAUDE.md`](../CLAUDE.md) (rules + stack), then:

- [Design](design.md) — Claude Design links, tokens → code, screen checklist
- [App icon](brand/app_icon.md) — the "ح بتحكي" icon: concept, construction, variants, rules
- [Getting started](getting_started.md) — run the app, env files
- [Backend](backend.md) — Supabase: setup, credentials, deploys, rules
- [Release & CI/CD](release.md) — how merging to `main` ships to the stores
- [Deep links](deep_links.md)
- [Security](security.md) — what is tested and how
- [Decisions](decisions/) — why the stack looks the way it does
- [Designs](designs/) — approved specs for big features, reviewed with EGM
  ([getting started](getting_started.md) → "Design reviews"); the build
  order is in [designs/README.md](designs/README.md)
- **Plan v2** (2026-12-05): [ADR 0002 · local-first data and fast media](decisions/0002-local-first-and-fast-media.md)
  and specs [11 Home v2](designs/11-home-v2.md) ·
  [12 local-first data](designs/12-local-first-data.md) ·
  [13 fast send](designs/13-fast-send.md) ·
  [14 offline listening](designs/14-offline-listening.md) ·
  [15 memories and reminders](designs/15-memories-and-reminders.md) ·
  [16 join and share](designs/16-join-and-share.md) ·
  [17 push](designs/17-push-new-stories.md) ·
  [18 reliability and trust](designs/18-reliability-and-trust.md)
- [Architecture](features/architecture.md) — how data and media flow
- [UX design](features/ux-design.md) — principles, navigation, tone

## Features
- [App update gate](features/app_update.md)
- [Settings (language & theme)](features/settings.md)
- [Store rating prompt](features/review_prompt.md)
- [Usage-data consent](features/consent.md)
- [Sign-in and account](features/auth.md)
- [Onboarding](features/onboarding.md)
- [Recording that survives anything](features/recording.md)
- [Search stories](features/search.md)
- [Transcripts](features/transcripts.md) (no provider chosen yet)
- [Invite and share with care](features/invite.md)
- [Remembrance (family who passed)](features/remembrance.md)
- [Elder mode](features/elder_mode.md)
- [Memories and gentle reminders](features/memories.md)
- [Download our stories](features/export.md)
- [Safety: terms, reports, hiding, leaving](features/safety.md)
- [Push notifications](features/push.md) (not live: needs owner setup)
