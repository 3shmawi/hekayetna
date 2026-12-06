import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:family_stories/main.dart' as app;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 11 AC-10, in demo mode: open Home, filter by Sitto in the rail,
  // long-press a card, play from the menu, open the story, go back.
  testWidgets('home: rail, long press, play from the menu, open, back', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();
    await skipFirstLaunch(tester);
    await beat(tester, 1500);
    expect(find.byType(StoryFeedPage), findsOneWidget);

    await tester.tap(find.text('Sitto Amina (sample)').first);
    await tester.pumpAndSettle();
    await beat(tester);

    // A cut title opens the card; an uncut one does nothing.
    await tester.tap(find.byKey(const Key('card_title')).first);
    await tester.pumpAndSettle();
    await beat(tester);

    await tester.longPress(find.byKey(const Key('card_title')).first);
    await tester.pumpAndSettle();
    await beat(tester);

    await tester.tap(find.text('Play'));
    await tester.pump(const Duration(milliseconds: 500));
    await beat(tester);

    await tester.longPress(find.byKey(const Key('card_title')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open story'));
    await tester.pumpAndSettle();
    expect(find.byType(StoryPage), findsOneWidget);
    await beat(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(StoryFeedPage), findsOneWidget);
    await beat(tester, 1500);
  });
}
