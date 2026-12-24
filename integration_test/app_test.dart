import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/features/settings/presentation/settings_view.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('starts on home, opens settings and switches the language', (
    tester,
  ) async {
    await restoringErrorHandlers(() async {
      debugPrint('[it] before app.main');
      await app.main();
      debugPrint('[it] app.main returned');
      await settle(tester);
      debugPrint('[it] first settle done');
      await skipFirstLaunch(tester);
      await beat(tester, 1500);

      expect(find.byType(StoryFeedPage), findsOneWidget);

      await waitFor(tester, find.text('Settings'));
      await tester.tap(find.text('Settings'));
      await settle(tester);
      await beat(tester);

      expect(find.byType(SettingsView), findsOneWidget);
      await beat(tester);

      // Language: the row opens a sheet; Arabic turns the app right-to-left.
      await tester.tap(find.byKey(const Key('settings_language')));
      await settle(tester);
      await beat(tester);
      await tester.tap(find.byKey(const Key('settings_choice_2')));
      await settle(tester);
      expect(
        Directionality.of(tester.element(find.byType(SettingsView))),
        TextDirection.rtl,
      );
      await beat(tester, 1500);
    });
  });

  testWidgets('the on-device database survives being closed (spec 12)', (
    tester,
  ) async {
    var store = LocalStore(LocalDatabase.onDevice());
    await store.wipe();
    await store.putSaved(RowKind.story, 's1', 'sp', {'title': 'حكاية'});
    await store.close();

    store = LocalStore(LocalDatabase.onDevice());
    expect(await store.row(RowKind.story, 's1'), {'title': 'حكاية'});

    await store.wipe();
    expect(await store.rows(RowKind.story), isEmpty);
    await store.close();
  });
}
