import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/mini_player.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

class _Playing extends AudioPlayerController {
  @override
  PlayerState build() => const PlayerState(
    storyId: 's1',
    title: 'The first Om Ali',
    status: PlayerStatus.playing,
    duration: Duration(seconds: 154),
    position: Duration(seconds: 62),
  );
}

GoRouter _router() => GoRouter(
  initialLocation: '/stories',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) =>
          HomeShell(shell: shell, location: state.uri.path),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/stories',
              builder: (_, _) => const Center(child: Text('tab stories')),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/record',
              builder: (_, _) => const Center(child: Text('tab record')),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/family',
              builder: (_, _) => const Center(child: Text('tab family')),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/settings',
      builder: (_, _) => const Scaffold(body: Text('settings page')),
    ),
  ],
);

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required bool flag,
    bool playing = false,
  }) async {
    tester.view
      ..physicalSize = const Size(375, 812) * 2
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        homeV2EnabledProvider.overrideWith((_) async => flag),
        lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
        if (playing) audioPlayerControllerProvider.overrideWith(_Playing.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp.router(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: _router(),
            // The Record ring loops; Reduce Motion lets pumpAndSettle end.
            builder: (context, child) => withReducedMotion(child!),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('flag off: the old tab bar', (tester) async {
    await pump(tester, flag: false);
    expect(find.byType(AppTabBar), findsOneWidget);
    expect(find.byType(AppFloatingTabBar), findsNothing);
  });

  testWidgets('flag on: the floating bar switches tabs and Record', (
    tester,
  ) async {
    final container = await pump(tester, flag: true);
    expect(find.byType(AppFloatingTabBar), findsOneWidget);
    expect(find.byType(AppTabBar), findsNothing);
    expect(find.text('tab stories'), findsOneWidget);
    expect(container.read(currentTabProvider), 0);

    await tester.tap(find.text('Family'));
    await tester.pumpAndSettle();
    expect(find.text('tab family'), findsOneWidget);
    expect(container.read(currentTabProvider), 2);

    await tester.tap(find.bySemanticsLabel(l10nEn.recordAStory));
    await tester.pumpAndSettle();
    expect(find.text('tab record'), findsOneWidget);
    expect(container.read(currentTabProvider), 1);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('settings page'), findsOneWidget);
  });

  testWidgets('the mini player hides while the playing card is on Home', (
    tester,
  ) async {
    final container = await pump(tester, flag: true, playing: true);
    expect(find.byType(MiniPlayer), findsOneWidget);
    container.read(playingCardVisibleProvider.notifier).set(visible: true);
    await tester.pumpAndSettle();
    expect(find.byType(MiniPlayer), findsNothing);
    // On another tab it shows again.
    await tester.tap(find.text('Family'));
    await tester.pumpAndSettle();
    expect(find.byType(MiniPlayer), findsOneWidget);
  });
}
