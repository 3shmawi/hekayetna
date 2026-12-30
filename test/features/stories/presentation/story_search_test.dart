import 'dart:async';

import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/presentation/story_search_page.dart';
import 'package:family_stories/features/stories/presentation/story_search_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/search_card.dart';

Story _s(String id, String title) => Story(
  id: id,
  spaceId: 's',
  title: title,
  topic: 'funny_memories',
  visibility: StoryVisibility.family,
  audioPath: 'a/$id',
  durationSeconds: 154,
  createdBy: 'u',
  createdAt: DateTime(2026),
  narratorIds: const ['sitto'],
);

Widget _view(
  AsyncValue<List<Story>> results, {
  String query = 'om',
  TextEditingController? controller,
  VoidCallback? onClear,
  VoidCallback? onRetry,
  ValueChanged<Story>? onOpen,
  String? loadingStoryId,
}) => StorySearchView(
  controller: controller ?? TextEditingController(text: query),
  query: query,
  results: results,
  storyCard: searchCard(
    names: const {'sitto': 'Sitto'},
    onOpen: onOpen,
    loadingStoryId: loadingStoryId,
  ),
  onChanged: (_) {},
  onClear: onClear ?? () {},
  onRetry: onRetry,
);

void main() {
  group('StorySearchView', () {
    testWidgets('empty query shows the helper text', (t) async {
      await t.pumpApp(_view(const AsyncData([]), query: ''));
      expect(find.text(l10nEn.searchHelper), findsOneWidget);
      expect(find.byType(HomeStoryCard), findsNothing);
      expect(find.byKey(const Key('search_clear_button')), findsNothing);
      await t.expectAccessible();
    });

    testWidgets('results are story cards; the field is focused', (t) async {
      await t.pumpApp(
        _view(AsyncData([_s('1', 'Om Ali'), _s('2', 'Om Ali again')])),
      );
      await t.pumpAndSettle();
      expect(find.byType(HomeStoryCard), findsNWidgets(2));
      expect(find.text('Om Ali'), findsOneWidget);
      expect(find.textContaining('Sitto'), findsWidgets);
      expect(find.text(l10nEn.searchStoriesHint), findsOneWidget);
      final field = t.widget<TextField>(find.byKey(const Key('search_field')));
      expect(field.autofocus, isTrue);
      await t.expectAccessible();
    });

    testWidgets('tapping a card opens that story', (t) async {
      Story? opened;
      await t.pumpApp(
        _view(AsyncData([_s('1', 'Om Ali')]), onOpen: (s) => opened = s),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Om Ali'));
      expect(opened?.id, '1');
    });

    testWidgets('only the loading story card shows the spinner', (t) async {
      await t.pumpApp(
        _view(
          AsyncData([_s('1', 'Om Ali'), _s('2', 'Om Ali again')]),
          loadingStoryId: '2',
        ),
      );
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('no results shows the empty view with the query', (t) async {
      await t.pumpApp(_view(const AsyncData([]), query: 'zebra'));
      expect(find.byType(EmptyView), findsOneWidget);
      expect(find.text(l10nEn.searchNoResultsTitle), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EmptyView),
          matching: find.textContaining('zebra'),
        ),
        findsOneWidget,
      );
      await t.expectAccessible();
    });

    testWidgets('a very long query is cut in the empty view', (t) async {
      final long = 'x' * 5000;
      await t.pumpApp(_view(const AsyncData([]), query: long));
      final inEmpty = find.descendant(
        of: find.byType(EmptyView),
        matching: find.textContaining('x'),
      );
      expect(inEmpty, findsWidgets);
      expect(
        find.descendant(
          of: find.byType(EmptyView),
          matching: find.textContaining(long),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(EmptyView),
          matching: find.textContaining('…'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('loading shows skeletons', (t) async {
      await t.pumpApp(_view(const AsyncLoading()));
      expect(find.byType(LoadingView), findsOneWidget);
      expect(find.byType(HomeStoryCard), findsNothing);
    });

    testWidgets('error shows retry', (t) async {
      var retried = 0;
      await t.pumpApp(
        _view(
          const AsyncError<List<Story>>(NetworkFailure(), StackTrace.empty),
          onRetry: () => retried++,
        ),
      );
      expect(find.byType(ErrorView), findsOneWidget);
      await t.tap(find.text(l10nEn.retry));
      expect(retried, 1);
      await t.expectAccessible();
    });

    testWidgets('the clear button shows with text and calls onClear', (
      t,
    ) async {
      var cleared = 0;
      await t.pumpApp(_view(const AsyncData([]), onClear: () => cleared++));
      await t.tap(find.byTooltip(l10nEn.searchClear));
      expect(cleared, 1);
    });

    testWidgets('Arabic renders with the Arabic hint', (t) async {
      await t.pumpApp(
        _view(const AsyncData([]), query: ''),
        locale: const Locale('ar'),
      );
      expect(find.text(l10nAr.searchStoriesHint), findsOneWidget);
      expect(find.text(l10nAr.searchHelper), findsOneWidget);
      await t.expectAccessible();
    });
  });

  group('StorySearchPage (demo data)', () {
    Future<void> pumpPage(WidgetTester t) async {
      t.view
        ..physicalSize = const Size(1125, 2436)
        ..devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final router = GoRouter(
        initialLocation: '/stories',
        routes: [
          GoRoute(
            path: '/stories',
            builder: (_, _) => const Scaffold(body: Text('feed')),
            routes: [
              GoRoute(
                path: 'search',
                builder: (_, _) => const StorySearchPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) =>
                    Scaffold(body: Text('story ${state.pathParameters['id']}')),
              ),
            ],
          ),
        ],
      );
      await t.pumpWidget(
        ProviderScope(
          child: AppUi.testWrap(
            ScreenUtilInit(
              designSize: AppDimens.designSize,
              builder: (context, _) => MaterialApp.router(
                theme: AppTheme.light,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                routerConfig: router,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      unawaited(router.push('/stories/search'));
      await t.pumpAndSettle();
    }

    Future<void> type(WidgetTester t, String text) async {
      await t.enterText(find.byKey(const Key('search_field')), text);
      await t.pump(kSearchDebounce + const Duration(milliseconds: 50));
      await t.pumpAndSettle();
    }

    testWidgets('typing filters, clearing resets, tapping opens', (t) async {
      await pumpPage(t);
      expect(find.text(l10nEn.searchHelper), findsOneWidget);
      expect(find.byType(HomeStoryCard), findsNothing);

      await type(t, 'om ali');
      expect(find.byType(HomeStoryCard), findsOneWidget);

      await type(t, 'zzzz');
      expect(find.byType(HomeStoryCard), findsNothing);
      expect(find.text(l10nEn.searchNoResultsTitle), findsOneWidget);

      // Narrator and topic match too.
      await type(t, 'amina');
      expect(find.byType(HomeStoryCard), findsOneWidget);
      await type(t, 'ramadan');
      expect(find.byType(HomeStoryCard), findsOneWidget);

      await t.tap(find.byKey(const Key('search_clear_button')));
      await t.pumpAndSettle();
      expect(find.byType(HomeStoryCard), findsNothing);
      expect(find.text(l10nEn.searchHelper), findsOneWidget);
      expect(
        t.widget<TextField>(find.byKey(const Key('search_field'))).controller,
        isA<TextEditingController>().having((c) => c.text, 'text', ''),
      );

      await type(t, 'om ali');
      await t.tap(find.byType(HomeStoryCard));
      await t.pumpAndSettle();
      expect(find.text('story s-om-ali'), findsOneWidget);
    });

    testWidgets('topic chips live here and narrow the results', (t) async {
      await pumpPage(t);
      // Topic and decade chips moved from Home to under the field.
      final chip = find.widgetWithText(
        AppChip,
        l10nEn.topic_ramadan_eid_traditions,
      );
      expect(chip, findsOneWidget);
      // With no words typed, the chip alone lists its stories.
      await t.tap(chip);
      await t.pumpAndSettle();
      expect(find.byType(HomeStoryCard), findsOneWidget);
      // Words and a chip together: both must match.
      await type(t, 'zzzz');
      expect(find.byType(HomeStoryCard), findsNothing);
      await type(t, 'om ali');
      expect(find.byType(HomeStoryCard), findsOneWidget);
      // The chip toggles off again and the helper returns with no words.
      await t.tap(chip);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('search_clear_button')));
      await t.pumpAndSettle();
      expect(find.byType(HomeStoryCard), findsNothing);
      expect(find.text(l10nEn.searchHelper), findsOneWidget);
    });

    testWidgets('results wait for the debounce', (t) async {
      await pumpPage(t);
      await t.enterText(find.byKey(const Key('search_field')), 'om ali');
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(HomeStoryCard), findsNothing);
      await t.pump(const Duration(milliseconds: 150));
      await t.pumpAndSettle();
      expect(find.byType(HomeStoryCard), findsOneWidget);
    });

    TextField field(WidgetTester t) =>
        t.widget<TextField>(find.byKey(const Key('search_field')));

    bool focused(WidgetTester t) =>
        t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

    testWidgets('the more button opens the preview', (t) async {
      await pumpPage(t);
      await type(t, 'om ali');
      await t.tap(find.byKey(const Key('card_more')));
      await t.pumpAndSettle();
      expect(find.text(l10nEn.storyMenuOpen), findsOneWidget);
      expect(t.testTextInput.isVisible, isFalse);
    });

    testWidgets('opening a story and coming back leaves the keyboard closed', (
      t,
    ) async {
      await pumpPage(t);
      await type(t, 'om ali');
      expect(focused(t), isTrue);
      expect(t.testTextInput.isVisible, isTrue);

      // As a screen reader does it: no pointer goes down outside the field.
      t.widget<HomeStoryCard>(find.byType(HomeStoryCard)).onOpen();
      await t.pumpAndSettle();
      expect(find.text('story s-om-ali'), findsOneWidget);
      GoRouter.of(t.element(find.text('story s-om-ali'))).pop();
      await t.pumpAndSettle();

      expect(focused(t), isFalse);
      expect(t.testTextInput.isVisible, isFalse);
    });

    testWidgets('a tap outside closes the keyboard; clear keeps it', (t) async {
      await pumpPage(t);
      await type(t, 'om ali');
      await t.tap(find.byKey(const Key('search_clear_button')));
      await t.pumpAndSettle();
      expect(focused(t), isTrue);
      expect(t.testTextInput.isVisible, isTrue);
      expect(field(t).controller?.text, isEmpty);

      await t.tapAt(const Offset(200, 600));
      await t.pumpAndSettle();
      expect(focused(t), isFalse);
      expect(t.testTextInput.isVisible, isFalse);
    });

    testWidgets('dragging the results closes the keyboard', (t) async {
      await pumpPage(t);
      await type(t, 'om ali');
      await t.drag(find.byType(HomeStoryCard), const Offset(0, -200));
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isFalse);
    });

    testWidgets('the header is the field and Cancel, no back chevron', (
      t,
    ) async {
      await pumpPage(t);
      expect(find.byTooltip('Back'), findsNothing);
      final cancel = t.getRect(find.byKey(const Key('search_cancel')));
      final box = t.getRect(find.byType(AppSearchField));
      expect(box.center.dy, moreOrLessEquals(cancel.center.dy, epsilon: 1));
      expect(cancel.left, greaterThan(box.right));
      expect(cancel.height, greaterThanOrEqualTo(48));
      expect(box.height, greaterThanOrEqualTo(48));
      expect(find.text(l10nEn.searchFieldLabel), findsNothing);
      await t.expectAccessible();
      await type(t, 'om ali');
      await t.expectAccessible();
      await type(t, 'zzzz');
      await t.expectAccessible();
    });

    testWidgets('Cancel closes the keyboard and leaves', (t) async {
      await pumpPage(t);
      await type(t, 'om ali');
      await t.tap(find.byKey(const Key('search_cancel')));
      await t.pumpAndSettle();
      expect(find.byType(StorySearchPage), findsNothing);
      expect(find.text('feed'), findsOneWidget);
      expect(t.testTextInput.isVisible, isFalse);
    });

    testWidgets('hostile input never throws or lists everything', (t) async {
      await pumpPage(t);
      for (final q in [
        '.*',
        '[(',
        '<script>alert(1)</script>',
        '\u202Eevil',
        '😀',
        'x' * 10000,
      ]) {
        await type(t, q);
        expect(find.byType(HomeStoryCard), findsNothing, reason: q);
        expect(t.takeException(), isNull, reason: q);
      }
    });
  });
}
