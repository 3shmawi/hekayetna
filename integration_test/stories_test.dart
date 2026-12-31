import 'package:family_stories/features/stories/presentation/mini_player.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:family_stories/main.dart' as app;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 03 AC-9, in demo mode: filter by Sitto, open the story, play,
  // change speed, go back and see the mini player.
  testWidgets('filter, open, play, skip, change speed, back, mini player', (
    tester,
  ) async {
    await app.main();
    await settle(tester);
    await skipFirstLaunch(tester);
    await beat(tester, 1500);
    expect(find.byType(StoryFeedPage), findsOneWidget);

    await tester.tap(find.text('Sitto Amina (sample)').first);
    await settle(tester);
    await beat(tester);

    await tester.longPress(find.byKey(const Key('card_title')).first);
    await settle(tester);
    await tester.tap(find.text('Open story'));
    await settle(tester);
    expect(find.byType(StoryPage), findsOneWidget);
    await beat(tester);

    await tester.tap(find.byTooltip('Play story'));
    await tester.pump(const Duration(milliseconds: 500));
    await beat(tester);
    // A word was missed: forward, then back again (spec 22a).
    await tester.tap(find.byTooltip('Forward 15 seconds'));
    await tester.pump(const Duration(milliseconds: 500));
    await beat(tester);
    await tester.tap(find.byTooltip('Back 15 seconds'));
    await tester.pump(const Duration(milliseconds: 500));
    await beat(tester);
    await tester.tap(find.text('1×'));
    await settle(tester);
    expect(find.text('1×'), findsNothing);
    await beat(tester);

    await tester.pageBack();
    await settle(tester);
    expect(find.byType(MiniPlayer), findsOneWidget);
    await beat(tester, 1500);
  });
}
