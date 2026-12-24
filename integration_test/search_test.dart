import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:family_stories/features/stories/presentation/story_search_page.dart';
import 'package:family_stories/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Search, in demo mode: open it from the feed, type a word, see the
  // match, clear the field, search again and open the story.
  testWidgets('search for a story and open it', (tester) async {
    await app.main();
    await settle(tester);
    await skipFirstLaunch(tester);
    await beat(tester, 1500);
    expect(find.byType(StoryFeedPage), findsOneWidget);

    await tester.tap(find.byKey(const Key('home_search_field')));
    await settle(tester);
    expect(find.byType(StorySearchPage), findsOneWidget);
    await beat(tester);

    await tester.enterText(find.byKey(const Key('search_field')), 'zebra');
    await tester.pump(kSearchDebounce + const Duration(milliseconds: 100));
    await settle(tester);
    expect(find.text('No stories found'), findsOneWidget);
    await beat(tester);

    await tester.tap(find.byKey(const Key('search_clear_button')));
    await settle(tester);
    await beat(tester);

    await tester.enterText(find.byKey(const Key('search_field')), 'sitto');
    await tester.pump(kSearchDebounce + const Duration(milliseconds: 100));
    await settle(tester);
    await beat(tester);

    await tester.tap(find.textContaining('The first Om Ali').first);
    await settle(tester);
    expect(find.byType(StoryPage), findsOneWidget);
    await beat(tester, 1500);
  });
}
