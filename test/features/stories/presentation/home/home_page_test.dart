import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_loading_view.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../helpers/pump_app.dart';
import '../../../../helpers/sync_fakes.dart';

/// The space never arrives: the first frames of a fresh start.
class _LoadingSpace extends CurrentSpaceNotifier {
  @override
  Future<FamilySpace?> build() => Completer<FamilySpace?>().future;
}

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

  testWidgets('first open: the shimmer while the family loads', (tester) async {
    await tester.pumpApp(
      withReducedMotion(
        ProviderScope(
          overrides: [
            currentSpaceProvider.overrideWith(_LoadingSpace.new),
            homeV2EnabledProvider.overrideWith((_) async => true),
          ],
          child: const StoryFeedPage(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(HomeLoadingView), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  for (final offline in [true, false]) {
    final says = offline ? 'says so' : 'says nothing';
    testWidgets('pull to refresh, offline $offline: $says', (tester) async {
      final store = memoryStore();
      addTearDown(store.close);
      final remote = FakeSyncRemote()..put(RowKind.story, storyRow('s1'));
      await tester.pumpApp(
        withReducedMotion(
          ProviderScope(
            overrides: [
              homeV2EnabledProvider.overrideWith((_) async => true),
              lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
              localStoreProvider.overrideWithValue(store),
              syncRemoteProvider.overrideWithValue(remote),
              currentUserIdProvider.overrideWithValue('u1'),
            ],
            child: const StoryFeedPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Om Ali'), findsOneWidget);

      if (offline) remote.pullError = const NetworkFailure();
      final pulls = remote.pulls;
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      // Not pumpAndSettle: it would wait until the message has faded.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(remote.pulls, greaterThan(pulls));
      expect(
        find.text(l10nEn.errorNetwork),
        offline ? findsOneWidget : findsNothing,
      );
      // The stories on the phone stay.
      expect(find.text('Om Ali'), findsOneWidget);
      // Unmounted here, so the engine drops its retry timer.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }
}
