import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../helpers/pump_app.dart';

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'home_last_visit_ms': DateTime(2026, 11).millisecondsSinceEpoch,
    });
    prefs = await SharedPreferences.getInstance();
  });

  Widget scope({required bool flag, Widget? child}) => ProviderScope(
    overrides: [
      homeV2EnabledProvider.overrideWith((_) async => flag),
      lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
      homeClockProvider.overrideWithValue(() => DateTime(2026, 12, 6, 12)),
    ],
    child: child ?? const StoryFeedPage(),
  );

  testWidgets('flag on: the feed page shows the new Home', (tester) async {
    await tester.pumpApp(withReducedMotion(scope(flag: true)));
    await tester.pumpAndSettle();
    expect(find.text('Hekayetna'), findsOneWidget);
    // The demo story is after the stored last visit, so it is new.
    expect(find.text('New since your last visit'), findsOneWidget);
    expect(find.text('The first Om Ali (sample)'), findsOneWidget);
    expect(find.byKey(const Key('rail_p-sitto')), findsOneWidget);
  });

  testWidgets("flag off: today's feed stays", (tester) async {
    await tester.pumpApp(withReducedMotion(scope(flag: false)));
    await tester.pumpAndSettle();
    expect(find.text('Hekayetna'), findsNothing);
    expect(find.byKey(const Key('home_search_button')), findsOneWidget);
  });

  testWidgets('leaving Home saves the last visit (AC-6)', (tester) async {
    await tester.pumpApp(withReducedMotion(scope(flag: true)));
    await tester.pumpAndSettle();
    expect(
      LastVisitStore(prefs).read(),
      DateTime(2026, 11),
      reason: 'opening Home does not move the stored time',
    );
    await tester.pumpApp(
      withReducedMotion(scope(flag: true, child: const SizedBox())),
    );
    await tester.pumpAndSettle();
    expect(LastVisitStore(prefs).read(), DateTime(2026, 12, 6, 12));
  });
}
