# Stories and player (spec 03)

## Layers
- Data: `StoryRepository`, `FamilyRepository`, `PhotoRepository` return
  `Future<Result<T>>` through `guard`. Implementations keep private raw
  methods and public guarded wrappers. Old callers use `.unwrap()` until
  their screens are rewritten (see `result.dart`).
- Errors: `FamilyFailure` (invalid invite code, member removed, not owner,
  cannot remove self, membership not found), mapped in `backend_errors.dart`.
- State: `story_providers.dart` (`currentSpaceProvider`,
  `storyFeedProvider(StoryFilter)`, `storyProvider(id)`, `personsProvider`,
  `membersProvider`, `storyActionsProvider`).
- Player: `player/audio_engine.dart` (fakeable just_audio wrapper) and
  `audio_player_controller.dart`. Refreshes the signed URL after 14 minutes
  or on a playback error. Speeds 0.75 to 1.5. Stops when the user changes.
- UI: pages read providers and pass plain values to views
  (`StoryFeedPage` to `StoryFeedView`, `StoryPage` to `StoryView`).
  `MiniPlayer` sits above the tab bar in `HomeShell` while a story plays and
  its page is not open.

## Analytics events (no titles, names or ids are sent)
`story_feed_filtered`, `story_opened`, `story_played`,
`story_speed_changed`, `story_deleted`, `story_edited`,
`stories_searched` (counts only).

## Known gaps
Search is built ([search.md](search.md)). Person-chip tap (spec 05), "selected people" visibility (spec 04),
dedicated goldens, and the demo integration test. See the PR checklist.

## Look (design parity)
The story page body follows the `StoryDetail` artboard: `AppTag` topic, 32/40
title, the player card (72px play button, "Told by" + narrator, a 40px
`WaveBars` scrubber, times row with a bordered speed pill), the description,
"In this story" person chips (avatar tones alternate) and the
`ConsequenceBox`. A story with no stored waveform draws a steady pattern
from its id (`pseudoWaveform`), never a plain bar. The scrubber is a slider
labelled "Position" whose value reads "1 minute 12 seconds of 2 minutes 34
seconds". Real-font shots: `test/screenshot/parity_shots_test.dart`.
