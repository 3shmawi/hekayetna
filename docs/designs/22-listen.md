# 22 · Listen: the story page, a person's page, remembrance

Status: approved by the owner on 2026-12-30, D1 to D3 and the remembrance copy included · Flag: `remembrance` (default becomes on) ·
PR titles: `feat: the story page is a player first` (22a), then
`feat: one page per person, with remembrance for everyone` (22b)

Design: [Missing screens](https://claude.ai/artifact/AFan5RSkFLDzmPjibwXrfU), boards
"2 · Listen" (approved) and "8 · A person's page" (approved).

## Why

- Listening is what most of the family does, and the story page still has the
  look from before Home v2, with no way to skip back when a word is missed.
- A person's page has two buttons for adding things above empty space, and
  none of their stories. Someone who passed has two pages: remembrance, and a
  second one for photos and relatives.
- Remembrance is built (spec 09) but off in production.

## What stays

Who can hear what, the player and its queue, resume, sending states, words
(spec 10, still inert), report and remove rules, the edit fields and their
checks. No migration, no backend change, no new route.

## 22a · The story page

1. Home's gradient; back and ⋯ as round buttons; no bottom bar, as today.
2. The narrator's picture or initial, the title, then one line: who told it,
   when, topic. "Recorded by" and "waiting to send" follow when they apply.
3. The waveform (drag to seek), the time, then one row: speed, back 15
   seconds, play, forward 15 seconds, keep on this phone. The row reads left
   to right in Arabic too, like every player. The keep button is hidden while
   stories are not kept on the phone.
4. Skipping stops at the start and the end. Before the story has played,
   skipping does nothing and the two buttons are disabled.
5. "Continue from 3:10" stays, as a line under the controls.
6. A group: **Who can listen** with the answer ("3 people"), opening the same
   choice as today; for a story someone else recorded it only states it.
   **The words** shows only when there are words.
7. In this story (people), the description, photos.
8. Edit, delete, report and the word choices stay in ⋯.

## 22b · A person's page

1. The bottom bar stays with Family selected. Back and ⋯ in the header; the
   name moves into the header once scrolled past.
2. **Header**: picture or initial, name, how they are related to you, birth.
3. **Play all · 23 stories**, then **Record with her / him**. With no stories,
   a short encouragement and Record becomes the main button. On your own page
   it says "Record yourself".
4. **Her / his stories**: the newest 3 with play, then See all.
5. **Family**: each confirmed or pending relative with how they are related to
   this person, opening their page; **Add a relative** last. Removing a
   relationship stays where it is today, on its row.
6. **Photos**, with Add a photo last. **A few words**. **Keep their stories on
   this phone**.
7. **Edit** moves into ⋯, beside report and remove, and opens a full-height
   sheet: name, she or he, birth, passing, a few words. "Exact birthday" and
   "passed away" are rows that open their fields, so they are not in the way.
   Closing with unsaved changes asks first.
8. **Someone who passed** gets the same page with the remembrance header: the
   ring portrait, years, the prayer line, **Hear his / her voice**, **Add a
   memory**, stories in their own voice, memories from the family, then the
   same Family, Photos and words. No Record button. The separate "Photos and
   relationships" page goes; its old address opens this page.
9. **Remembrance is on for everyone.** `remembranceEnabledProvider` uses
   `defaultValue: true`; setting the flag to false in PostHog turns it off for
   people who allowed usage data. This also turns on the anniversary card on
   Home from 3 days before to 3 days after an exact date of passing.
10. Loading is a shimmer; a failed load is an error with Retry, and a failed
    photo list does not hide the person.

## Copy to approve

The sensitive copy is the table "Copy for owner review" in
[remembrance](../features/remembrance.md). In short: «الله يرحمه / يرحمها»
(Arabic only, can be turned off per person), «اسمع صوته / صوتها»,
«العيلة بتسمع {name} النهارده…», «ذكريات من العيلة», «ضيف ذكرى».

## Privacy and safety

- Play all, counts and lists use only stories this member may hear. Row-level
  security decides, as today.
- No names, ids or dates in analytics; nothing new is stored or sent.
- An edit still goes through the same validation, and terms come first.

## Analytics

New: `story_skipped` {direction: back|forward}. The rest is unchanged:
`remembrance_opened`, `remembrance_played`, `memory_recorded`,
`anniversary_card_shown`.

## Acceptance criteria

- **AC-1** Story page: play, seek, skip (including at both ends), speed, keep
  and continue all work, and progress matches the sound.
- **AC-2** A story someone else recorded has no edit, delete or listener
  change; your own has no report.
- **AC-3** The story page's loading, not shared, error and sending states stay.
- **AC-4** Person page: with stories, without, yourself, unknown gender, no
  relatives, no photos, photos failed to load.
- **AC-5** Someone who passed: with and without a voice, inside and outside
  the anniversary days, prayer line on and off, flag off.
- **AC-6** `?view=details` opens the person's page; hostile ids stay covered.
- **AC-7** Closing Edit with changes asks; without changes it just closes.
- **AC-8** Targets at least 48, `expectAccessible()`, no overflow at 320 wide
  or text scale 2.0. Both players' controls have names for screen readers.
- **AC-9** Goldens for each page and state above, light/dark × en/ar.
- **AC-10** Integration tests: listen and skip; open a person, play, edit; the
  existing remembrance flow.
- **AC-11** Docs updated, and checked by the owner on a phone from TestFlight.

## Decisions for the owner

| # | Question | Proposal |
|---|---|---|
| D1 | Turn remembrance on for everyone, with this copy? | Yes, once you have read the copy |
| D2 | One page per person, instead of two for someone who passed? | Yes |
| D3 | Move Edit into the ⋯ menu? | Yes: it is used rarely, listening often |

The EGM review plugin was not loaded in this session, so this spec has not had
an outside review.
