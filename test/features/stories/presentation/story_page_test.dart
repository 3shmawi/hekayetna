import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/elder.dart' show ElderEngine;
import '../../../helpers/fake_library.dart';
import '../../../helpers/pump_app.dart';

/// What the story page wires up (spec 22a). Demo mode signs in as
/// `demo-user`.
Story _story({
  String createdBy = 'someone-else',
  StoryVisibility visibility = StoryVisibility.family,
}) => Story(
  id: 's1',
  spaceId: 'sp',
  title: 'Om Ali',
  visibility: visibility,
  recipientUserIds: const ['demo-user'],
  narratorIds: const ['sitto'],
  audioPath: 'a/b.wav',
  durationSeconds: 100,
  createdBy: createdBy,
  createdAt: DateTime(2026),
);

class _Fixed extends StoryNotifier {
  _Fixed(super.storyId, this.story);

  final Story story;

  @override
  Future<Story?> build() async => story;
}

/// Its position follows seeks, like a real player's.
class _Engine extends ElderEngine {
  @override
  Future<void> seek(Duration p) async => position = p;
}

void main() {
  Future<void> pump(
    WidgetTester t, {
    Story? story,
    FakeLibrary? library,
  }) async {
    await t.pumpApp(
      ProviderScope(
        overrides: [
          storyProvider.overrideWith2((id) => _Fixed(id, story ?? _story())),
          audioLibraryProvider.overrideWithValue(library),
          audioEngineProvider.overrideWithValue(_Engine()),
        ],
        child: Builder(
          builder: (context) =>
              withReducedMotion(const StoryPage(storyId: 's1')),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  final keep = find.byKey(const Key('story_keep'));

  testWidgets('keep is hidden without the library and for own recordings', (
    t,
  ) async {
    await pump(t);
    expect(keep, findsNothing);
    await t.pumpWidget(const SizedBox());
    await pump(t, library: FakeLibrary(const AudioShelf(own: {'s1'})));
    expect(keep, findsNothing);
  });

  testWidgets('keep pins the story, and the next tap removes it', (t) async {
    final library = FakeLibrary(const AudioShelf());
    await pump(t, library: library);
    await t.tap(keep);
    library.shelf.value = const AsyncValue.data(
      AudioShelf(pinnedStories: {'s1'}, onPhone: {'s1'}),
    );
    await t.pumpAndSettle();
    await t.tap(keep);
    expect(library.calls, ['pin story s1', 'remove s1']);
  });

  testWidgets('kept through its narrator: on, and not changed here', (t) async {
    final library = FakeLibrary(const AudioShelf(pinnedPeople: {'sitto'}));
    await pump(t, library: library);
    expect(t.widget<IconButton>(keep).onPressed, isNull);
    await t.tap(keep);
    expect(library.calls, isEmpty);
  });

  testWidgets('a listener of a story for chosen people is given no number', (
    t,
  ) async {
    await pump(t, story: _story(visibility: StoryVisibility.selected));
    expect(find.text(l10nEn.visibilitySelectedPeople), findsOneWidget);
    expect(find.text(l10nEn.storyVisChosen), findsOneWidget);
    expect(find.textContaining('1 person'), findsNothing);
  });

  testWidgets('play, forward 15 and back 15', (t) async {
    await pump(t);
    await t.tap(find.byTooltip(l10nEn.storyPlay));
    await t.pump();
    final container = ProviderScope.containerOf(
      t.element(find.byType(StoryPage)),
    );
    Duration at() => container.read(audioPlayerControllerProvider).position;
    await t.tap(find.byTooltip(l10nEn.storySkipForward));
    await t.pump();
    expect(at(), const Duration(seconds: 15));
    await t.tap(find.byTooltip(l10nEn.storySkipBack));
    await t.pump();
    expect(at(), Duration.zero);
  });
}
