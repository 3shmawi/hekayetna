import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/data/recent_searches_store.dart';
import 'package:family_stories/features/stories/data/share_search_flag.dart';
import 'package:family_stories/features/stories/presentation/story_search_page.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/pump_app.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpPage(
    WidgetTester t, {
    bool care = true,
    Locale locale = const Locale('en'),
    ThemeData? theme,
    double textScale = 1,
  }) async {
    t.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const StorySearchPage()),
        GoRoute(
          path: '/family/people/:id',
          builder: (_, s) =>
              Scaffold(body: Text('person ${s.pathParameters['id']}')),
        ),
        GoRoute(
          path: '/stories/:id',
          builder: (_, s) =>
              Scaffold(body: Text('story ${s.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          shareAndSearchEnabledProvider.overrideWith((_) async => care),
        ],
        child: AppUi.testWrap(
          ScreenUtilInit(
            designSize: AppDimens.designSize,
            builder: (context, _) => MaterialApp.router(
              locale: locale,
              theme: theme ?? AppTheme.light,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String text) async {
    await t.enterText(find.byKey(const Key('search_field')), text);
    await t.pump(kSearchDebounce + const Duration(milliseconds: 50));
    await t.pumpAndSettle();
  }

  testWidgets('People then Stories; a person opens their page', (t) async {
    await pumpPage(t);
    await type(t, 'sitto');

    final people = find.text(l10nEn.searchPeople);
    final stories = find.text(l10nEn.stories);
    final person = find.byKey(const Key('search_person_p-sitto'));
    expect(person, findsOneWidget);
    expect(find.byType(HomeStoryCard), findsOneWidget);
    // The stories they tell, counted from what is loaded.
    expect(
      find.descendant(of: person, matching: find.text('1 story')),
      findsOneWidget,
    );
    expect(t.getTopLeft(people).dy, lessThan(t.getTopLeft(person).dy));
    expect(
      t.getTopLeft(stories).dy,
      lessThan(t.getTopLeft(find.byType(HomeStoryCard)).dy),
    );
    await t.expectAccessible();

    await t.tap(person);
    await t.pumpAndSettle();
    expect(find.text('person p-sitto'), findsOneWidget);
    expect(await RecentSearchesStore().read(), ['sitto']);
  });

  testWidgets('recents: stored on open or submit only, again, remove, clear', (
    t,
  ) async {
    await RecentSearchesStore().add('zebra');
    await RecentSearchesStore().add('om ali');
    await pumpPage(t);
    expect(find.text(l10nEn.searchRecent), findsOneWidget);
    await t.expectAccessible();

    // Typing alone stores nothing.
    await type(t, 'amina');
    expect((await RecentSearchesStore().read()).first, 'om ali');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect((await RecentSearchesStore().read()).first, 'amina');

    await t.tap(find.byKey(const Key('search_clear_button')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('search_recent_remove_zebra')));
    await t.pumpAndSettle();
    expect(find.text('zebra'), findsNothing);

    await t.tap(find.byKey(const Key('search_recent_om ali')));
    await t.pumpAndSettle();
    expect(find.byType(HomeStoryCard), findsOneWidget);

    await t.tap(find.byKey(const Key('search_clear_button')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('search_recent_clear')));
    await t.pumpAndSettle();
    expect(await RecentSearchesStore().read(), isEmpty);
    expect(find.text(l10nEn.searchRecent), findsNothing);
  });

  testWidgets('hostile input never throws', (t) async {
    await pumpPage(t);
    for (final q in ['.*', '[(', '<script>', '\u200B\u202E', 'x' * 5000]) {
      await type(t, q);
      expect(t.takeException(), isNull, reason: q);
      expect(find.byKey(const Key('search_person_p-sitto')), findsNothing);
      expect(find.byType(HomeStoryCard), findsNothing);
    }
  });

  testWidgets('Arabic, dark and 200 % text', (t) async {
    await RecentSearchesStore().add('ستو');
    await pumpPage(
      t,
      locale: const Locale('ar'),
      theme: AppTheme.dark,
      textScale: 2,
    );
    expect(find.text(l10nAr.searchRecent), findsOneWidget);
    expect(t.takeException(), isNull);
    await type(t, 'sitto');
    expect(find.text(l10nAr.searchPeople), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.expectAccessible();
  });

  testWidgets('flag off: no groups, people or recents', (t) async {
    await RecentSearchesStore().add('om ali');
    await pumpPage(t, care: false);
    expect(find.text(l10nEn.searchRecent), findsNothing);

    await type(t, 'sitto');
    expect(find.byKey(const Key('search_person_p-sitto')), findsNothing);
    await t.tap(find.byType(HomeStoryCard));
    await t.pumpAndSettle();
    expect(await RecentSearchesStore().read(), ['om ali']);
  });
}
