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

class _Paused extends AudioPlayerController {
  @override
  PlayerState build() => const PlayerState(
    storyId: 's1',
    title: 'The first Om Ali',
    status: PlayerStatus.paused,
    duration: Duration(seconds: 154),
    position: Duration(seconds: 62),
  );
}

/// Counts taps on the button at the bottom of the test sheet.
int _sheetTaps = 0;

/// A tab page with a button that opens a sheet from inside the tab's own
/// navigator, as screens do.
class _SheetHost extends StatelessWidget {
  const _SheetHost();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('tab stories'),
        TextButton(
          key: const Key('open_sheet'),
          onPressed: () => showAppSheet<void>(
            context,
            builder: (sheet) => TextButton(
              key: const Key('sheet_bottom_button'),
              onPressed: () => _sheetTaps++,
              child: const Text('bottom of the sheet'),
            ),
          ),
          child: const Text('open'),
        ),
      ],
    ),
  );
}

GoRouter _router(String location) => GoRouter(
  initialLocation: location,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) =>
          HomeShell(shell: shell, location: state.uri.path),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/stories', builder: (_, _) => const _SheetHost()),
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
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, _) => AppScaffold(
                title: 'Settings header',
                body: Center(
                  child: TextButton(
                    key: const Key('open_storage'),
                    onPressed: () => context.push('/settings/storage'),
                    child: const Text('tab settings'),
                  ),
                ),
              ),
              routes: [
                GoRoute(
                  path: 'storage',
                  builder: (_, _) => const AppScaffold(
                    title: 'Storage header',
                    body: Center(child: Text('storage page')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required bool flag,
    bool playing = false,
    bool paused = false,
    double homeIndicator = 0,
    String location = '/stories',
  }) async {
    tester.view
      ..physicalSize = const Size(375, 812) * 2
      ..devicePixelRatio = 2
      ..padding = FakeViewPadding(bottom: homeIndicator * 2)
      ..viewPadding = FakeViewPadding(bottom: homeIndicator * 2);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        homeV2EnabledProvider.overrideWith((_) async => flag),
        lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
        if (playing) audioPlayerControllerProvider.overrideWith(_Playing.new),
        if (paused) audioPlayerControllerProvider.overrideWith(_Paused.new),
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
            routerConfig: _router(location),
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
  });

  FloatingTab? selected(WidgetTester tester) =>
      tester.widget<AppFloatingTabBar>(find.byType(AppFloatingTabBar)).selected;

  testWidgets('Settings is a tab: bar stays, no back button, and back to '
      'Stories', (tester) async {
    final container = await pump(tester, flag: true);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('tab settings'), findsOneWidget);
    expect(find.byType(AppFloatingTabBar), findsOneWidget);
    expect(selected(tester), FloatingTab.settings);
    expect(find.byTooltip('Back'), findsNothing);
    expect(container.read(currentTabProvider), 3);

    await tester.tap(find.text('Stories'));
    await tester.pumpAndSettle();
    expect(find.text('tab stories'), findsOneWidget);
    expect(container.read(currentTabProvider), 0);
  });

  testWidgets('Storage keeps the bar; back and the tab return to Settings', (
    tester,
  ) async {
    await pump(tester, flag: true, location: '/settings');
    for (final leave in [
      () => tester.tap(find.byTooltip('Back')),
      () => tester.tap(find.text('Settings')),
    ]) {
      await tester.tap(find.byKey(const Key('open_storage')));
      await tester.pumpAndSettle();
      expect(find.text('storage page'), findsOneWidget);
      expect(find.byType(AppFloatingTabBar), findsOneWidget);
      expect(selected(tester), FloatingTab.settings);
      expect(find.byTooltip('Back'), findsOneWidget);

      await leave();
      await tester.pumpAndSettle();
      expect(find.text('storage page'), findsNothing);
      expect(find.text('tab settings'), findsOneWidget);
    }
  });

  testWidgets('flag off: on Settings the old bar highlights nothing', (
    tester,
  ) async {
    await pump(tester, flag: false, location: '/settings');
    expect(find.byType(AppTabBar), findsOneWidget);
    expect(find.text('tab settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Stories'));
    await tester.pumpAndSettle();
    expect(find.text('tab stories'), findsOneWidget);
  });

  testWidgets('a sheet opened from a tab lies over the bar, not under it', (
    tester,
  ) async {
    _sheetTaps = 0;
    await pump(tester, flag: true, homeIndicator: 34);
    final bar = tester.getRect(find.byType(AppFloatingTabBar));
    await tester.tap(find.byKey(const Key('open_sheet')));
    await tester.pumpAndSettle();

    final button = find.byKey(const Key('sheet_bottom_button'));
    final context = tester.element(button);
    expect(Navigator.of(context), Navigator.of(context, rootNavigator: true));
    // It sits where the bar is, and the tap reaches it.
    expect(tester.getRect(button).bottom, greaterThan(bar.top));
    expect(button.hitTestable(), findsOneWidget);
    // Above the home indicator.
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(812 - 34));
    await tester.tap(button);
    expect(_sheetTaps, 1);
  });

  testWidgets('the mini player takes the full width', (tester) async {
    await pump(tester, flag: true, playing: true);
    final rect = tester.getRect(find.byType(MiniPlayer));
    expect(rect.left, moreOrLessEquals(AppDimens.floatingBarSide));
    expect(rect.width, moreOrLessEquals(375 - 2 * AppDimens.floatingBarSide));
  });

  testWidgets('on Record a paused mini player is hidden', (tester) async {
    await pump(tester, flag: true, paused: true);
    expect(find.byType(MiniPlayer), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(l10nEn.recordAStory));
    await tester.pumpAndSettle();
    expect(find.byType(MiniPlayer), findsNothing);
  });

  testWidgets('on Record a playing mini player stays', (tester) async {
    await pump(tester, flag: true, playing: true);
    await tester.tap(find.bySemanticsLabel(l10nEn.recordAStory));
    await tester.pumpAndSettle();
    expect(find.byType(MiniPlayer), findsOneWidget);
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
