import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';
import 'home/home_test_data.dart';

/// The "Waiting to send" line of spec 12.
void main() {
  testWidgets('the card of a waiting story says so', (tester) async {
    await tester.pumpApp(withReducedMotion(homeView(waitingIds: {'n1'})));
    await tester.pumpAndSettle();

    expect(find.textContaining(l10nEn.waitingToSend), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('no card says so when nothing waits', (tester) async {
    await tester.pumpApp(withReducedMotion(homeView()));
    await tester.pumpAndSettle();

    expect(find.textContaining(l10nEn.waitingToSend), findsNothing);
  });

  for (final (locale, l10n) in [
    (const Locale('en'), l10nEn),
    (const Locale('ar'), l10nAr),
  ]) {
    testWidgets('the story page adds it to the meta line ($locale)', (
      tester,
    ) async {
      await tester.pumpApp(
        StoryView(
          story: Story(
            id: 's1',
            spaceId: 'sp',
            title: 'Om Ali',
            approxDateLabel: '1950s',
            visibility: StoryVisibility.family,
            audioPath: 'a/b.wav',
            durationSeconds: 154,
            createdBy: 'me',
            createdAt: DateTime(2026),
          ),
          player: const PlayerState(),
          narratorName: 'Sitto',
          recordedBy: 'Mona',
          waitingToSend: true,
          isCreator: true,
          visibilityNote: 'note',
          onToggle: () {},
          onSeek: (_) {},
          onSpeed: () {},
          onMenu: (_) {},
        ),
        locale: locale,
      );

      // The date moved up beside the narrator (spec 22a).
      expect(find.text('${l10n.storyTold('Sitto')} · 1950s'), findsOneWidget);
      expect(find.text('Mona · ${l10n.waitingToSend}'), findsOneWidget);
      await tester.expectAccessible();
    });
  }
}
