import 'dart:async';

import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/theme/hekayetna_colors.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/family_graph.dart';
import 'package:family_stories/features/family/domain/family_layout.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/family/presentation/family_tab_page.dart';
import 'package:family_stories/features/family/presentation/family_tree_canvas.dart';
import 'package:family_stories/features/family/presentation/family_tree_page.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/family/presentation/person_sheet.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/pump_app.dart';
import '../domain/family_fixtures.dart';

FamilyGraph _graph({bool pending = false}) {
  final fam = bigFamily();
  return FamilyGraph.build(
    persons: fam.persons,
    relationships: [
      ...fam.rels,
      if (pending) parentOf('mama', 'khalSon', RelationshipStatus.pending),
    ],
    meId: 'me',
    storiesByNarrator: {
      'sitto': [120, 120, 120, 120],
    },
  );
}

Story _story(String id) => Story(
  id: id,
  spaceId: 's',
  title: 'Story $id',
  visibility: StoryVisibility.family,
  audioPath: 'p/$id.wav',
  durationSeconds: 120,
  createdBy: 'u',
  createdAt: DateTime(2026),
  narratorIds: const ['sitto'],
);

class _Feed extends StoryFeedNotifier {
  _Feed(super.filter);
  @override
  Future<List<Story>> build() async => [
    for (final id in ['a', 'b', 'c', 'd']) _story(id),
  ];
}

class _Player extends AudioPlayerController {
  static final queued = <String>[];
  @override
  PlayerState build() => const PlayerState();
  @override
  Future<void> playQueue(List<Story> stories, {String from = 'other'}) async =>
      queued.addAll(stories.map((s) => s.id));
}

class _NoSpace extends CurrentSpaceNotifier {
  @override
  Future<FamilySpace?> build() async =>
      const FamilySpace(id: 's', name: 'Ashmawy', inviteCode: 'X');
}

const _longName =
    'The very long name of the Abdel-Rahman Ashmawy family of Heliopolis';

/// What the page asked its host to open.
final _opened = <String>[];

Widget _page({String name = 'Ashmawy'}) => FamilyTreePage(
  spaceId: 's',
  spaceName: name,
  onOpenPerson: (id) => _opened.add('person:$id'),
  onOpenDetails: (id) => _opened.add('details:$id'),
);

/// The page as the Family tab of a shell with the floating bar, so the sheet's
/// root navigator matters.
Future<GoRouter> _pumpShell(
  WidgetTester t, {
  FamilyGraph? graph,
  String name = 'Ashmawy',
  Size size = const Size(375, 812),
  Locale locale = const Locale('en'),
}) async {
  t.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(t.view.reset);
  // The bar's Record button breathes for ever unless motion is reduced.
  t.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final router = GoRouter(
    initialLocation: AppRoutes.family,
    routes: [
      GoRoute(
        path: AppRoutes.familyManage,
        builder: (_, _) => const Text('manage'),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            HomeShell(shell: shell, location: state.uri.path),
        branches: [
          for (final (path, child) in [
            (AppRoutes.stories, const Text('stories-tab')),
            (AppRoutes.record, const Text('record-tab')),
            (
              AppRoutes.family,
              BrandBackground(
                child: SafeArea(bottom: false, child: _page(name: name)),
              ),
            ),
            (AppRoutes.settings, const Text('settings-tab')),
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: path, builder: (_, _) => child)],
            ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await t.pumpWidget(
    ProviderScope(
      // A second pump in one test starts afresh.
      key: UniqueKey(),
      overrides: [
        homeV2EnabledProvider.overrideWith((_) async => true),
        familyGraphProvider.overrideWith((ref, _) async => graph ?? _graph()),
        storyFeedProvider.overrideWith2(_Feed.new),
        audioPlayerControllerProvider.overrideWith(_Player.new),
      ],
      child: ScreenUtilInit(
        designSize: AppDimens.designSize,
        builder: (context, _) => MaterialApp.router(
          locale: locale,
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return router;
}

Finder _node(String id) =>
    find.bySemanticsLabel(RegExp('^${RegExp.escape(id)}[,،]'));

Future<void> _openSheet(WidgetTester t, [String id = 'sitto']) async {
  // The whole family first: not everyone is near "me" on a phone.
  await t.tap(find.byTooltip(l10nEn.treeFit));
  await t.pumpAndSettle();
  await t.tap(find.text(id).first);
  await t.pumpAndSettle();
  expect(find.byType(PersonSheet), findsOneWidget);
}

TreePainter _painter(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
    .map((w) => w.painter)
    .whereType<TreePainter>()
    .single;

/// How many nodes have the halo ring ("me" and the selected person).
int _halos(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .where((p) => p.runtimeType.toString() == '_RingPainter')
    // The painter is private to the canvas; read its flag reflectively.
    .where((p) => (p! as dynamic).highlighted as bool)
    .length;

void main() {
  setUp(() {
    _opened.clear();
    _Player.queued.clear();
  });

  group('AC-1: the flag', () {
    Future<void> pumpTab(WidgetTester t, Future<bool> Function() flag) {
      t.view
        ..physicalSize = const Size(375, 812) * 2
        ..devicePixelRatio = 2;
      addTearDown(t.view.reset);
      return t.pumpWidget(
        ProviderScope(
          overrides: [
            familyTreeGraphEnabledProvider.overrideWith((_) => flag()),
            currentSpaceProvider.overrideWith(_NoSpace.new),
            familyGraphProvider.overrideWith((ref, _) async => _graph()),
            storyFeedProvider.overrideWith2(_Feed.new),
          ],
          child: ScreenUtilInit(
            designSize: AppDimens.designSize,
            builder: (context, _) => MaterialApp(
              theme: AppTheme.light,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(body: FamilyTabPage()),
            ),
          ),
        ),
      );
    }

    test('is on when nothing says otherwise', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        await container.read(familyTreeGraphEnabledProvider.future),
        isTrue,
      );
    });

    testWidgets('on: the map', (t) async {
      await pumpTab(t, () async => true);
      await t.pumpAndSettle();
      expect(find.byType(FamilyTreeCanvas), findsOneWidget);
      expect(find.byType(BrandBackground), findsOneWidget);
    });

    testWidgets('off: the list', (t) async {
      await pumpTab(t, () async => false);
      await t.pump();
      await t.pump();
      expect(find.byType(FamilyHomeScreen), findsOneWidget);
      expect(find.byType(FamilyTreePage), findsNothing);
    });

    testWidgets('still loading: the shape of the map, not the list', (t) async {
      final never = Completer<bool>();
      await pumpTab(t, () => never.future);
      await t.pump();
      expect(find.byType(FamilyHomeScreen), findsNothing);
      expect(
        t.widget<SkeletonList>(find.byType(SkeletonList)).kind,
        SkeletonKind.map,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('AC-3: nothing stays under the controls and the bar', () {
    for (final size in const [Size(375, 667), Size(320, 568)]) {
      for (final inset in const [100.0, 160.0]) {
        testWidgets('${size.width}x${size.height}, bar $inset', (t) async {
          final controller = FamilyTreeController();
          final g = _graph(pending: true);
          t.view
            ..physicalSize = size * 2
            ..devicePixelRatio = 2;
          addTearDown(t.view.reset);
          await t.pumpWidget(
            ScreenUtilInit(
              designSize: AppDimens.designSize,
              builder: (context, _) => MaterialApp(
                theme: AppTheme.light,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: Builder(
                    builder: (context) => MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(padding: EdgeInsets.only(bottom: inset)),
                      child: FamilyTreeCanvas(
                        graph: g,
                        controller: controller,
                        onTapPerson: (_) {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final handle = t.ensureSemantics();
          // The legend is the highest thing floating over the map.
          double top() => t.getRect(find.text(l10nEn.treeLegendStories)).top;
          expect(top(), lessThan(size.height - inset));
          // Opening position: "me" is in the free area.
          expect(t.getRect(_node('me')).bottom, lessThan(top()));
          final layout = layoutFamily(g);
          for (final id in layout.nodes.keys) {
            controller.focusOn(id);
            await t.pump();
            expect(
              t.getRect(_node(id)).bottom,
              lessThan(top()),
              reason: '$id is under the controls after focus',
            );
          }
          // The last row can be dragged clear by hand too.
          final last = layout.nodes.values.reduce(
            (a, b) => a.center.dy >= b.center.dy ? a : b,
          );
          controller.focusOn(last.id);
          await t.pump();
          for (var i = 0; i < 8; i++) {
            await t.drag(find.byType(InteractiveViewer), const Offset(0, -200));
            await t.pumpAndSettle();
          }
          final node = find.text(last.id);
          expect(node, findsWidgets);
          expect(t.getRect(node.first).bottom, lessThan(top()));
          handle.dispose();
        });
      }
    }

    testWidgets('each control is at least 48 wide and high', (t) async {
      await _pumpShell(t, size: const Size(320, 568));
      for (final tip in [
        l10nEn.treeZoomOut,
        l10nEn.treeZoomIn,
        l10nEn.treeFit,
        l10nEn.treeCenterMe,
      ]) {
        final size = t.getSize(
          find.ancestor(
            of: find.byTooltip(tip),
            matching: find.byType(IconButton),
          ),
        );
        expect(size.width, greaterThanOrEqualTo(48), reason: tip);
        expect(size.height, greaterThanOrEqualTo(48), reason: tip);
      }
    });

    testWidgets('the controls sit above the floating bar', (t) async {
      await _pumpShell(t);
      expect(
        t.getRect(find.byTooltip(l10nEn.treeFit)).bottom,
        lessThanOrEqualTo(t.getRect(find.byType(AppFloatingTabBar)).top),
      );
    });
  });

  testWidgets('AC-4: the path and halo show while the sheet is open', (
    t,
  ) async {
    await _pumpShell(t);
    expect(_painter(t).litRopes, isNull);
    expect(_halos(t), 1);
    await _openSheet(t);
    expect(_painter(t).litRopes, isNotEmpty);
    expect(_halos(t), 2);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(_painter(t).litRopes, isNull);
    expect(_halos(t), 1);
  });

  group('AC-5: the sheet covers the bar and every action works', () {
    testWidgets('it covers the floating bar', (t) async {
      await _pumpShell(t);
      await _openSheet(t);
      expect(
        t.getRect(find.byType(PersonSheet)).bottom,
        greaterThan(t.getRect(find.byType(AppFloatingTabBar)).top),
      );
      expect(find.byType(AppFloatingTabBar).hitTestable(), findsNothing);
    });

    for (final (key, expected) in const [
      ('person_photos', 'details:sitto'),
      ('person_edit', 'details:sitto'),
    ]) {
      testWidgets('⋯ $key closes the menu and the sheet', (t) async {
        await _pumpShell(t);
        await _openSheet(t);
        await t.tap(find.byKey(const Key('person_more')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
        expect(find.byType(PersonSheet), findsNothing);
        expect(find.byKey(Key(key)), findsNothing);
        expect(_opened, [expected]);
      });
    }

    testWidgets('Add a relative', (t) async {
      await _pumpShell(t);
      await _openSheet(t);
      await t.tap(find.text(l10nEn.personAddRelative));
      await t.pumpAndSettle();
      expect(find.byType(PersonSheet), findsNothing);
      expect(_opened, ['details:sitto']);
    });

    testWidgets('See all goes to the stories tab', (t) async {
      final router = await _pumpShell(t);
      await _openSheet(t);
      await t.tap(find.text(l10nEn.personSeeAll(4)));
      await t.pumpAndSettle();
      expect(find.byType(PersonSheet), findsNothing);
      expect(router.state.uri.path, AppRoutes.stories);
    });

    testWidgets('Play all', (t) async {
      await _pumpShell(t);
      await _openSheet(t);
      await t.tap(find.text(l10nEn.personPlayAll));
      await t.pumpAndSettle();
      expect(find.byType(PersonSheet), findsNothing);
      expect(_Player.queued, ['a', 'b', 'c', 'd']);
    });

    testWidgets('Record is filled and returns the record action', (t) async {
      await _pumpShell(t);
      PersonAction? action;
      unawaited(
        showPersonSheet(
          t.element(find.byType(FamilyTreePage)),
          graph: _graph(),
          personId: 'sitto',
        ).then((a) => action = a),
      );
      await t.pumpAndSettle();
      final record = find.widgetWithText(AppButton, l10nEn.personRecordHer);
      final ink = t.widget<Text>(find.text(l10nEn.personRecordHer)).style!;
      expect(ink.color, AppTheme.light.extension<HekayetnaColors>()!.onRecord);
      await t.tap(record);
      await t.pumpAndSettle();
      expect(action, PersonAction.record);
      expect(find.byType(PersonSheet), findsNothing);
    });

    testWidgets('one topic or none shows no topic chips', (t) async {
      await _pumpShell(t);
      await _openSheet(t);
      expect(find.byType(AppChip), findsNothing);
      expect(find.textContaining('4 stories'), findsWidgets);
    });
  });

  group('AC-6: accessible', () {
    testWidgets('the map and its header', (t) async {
      await _pumpShell(t, graph: _graph(pending: true));
      await t.expectAccessible();
    });

    testWidgets('the sheet', (t) async {
      await _pumpShell(t);
      await _openSheet(t);
      await t.expectAccessible();
    });

    testWidgets('the empty map', (t) async {
      await _pumpShell(t, graph: _empty());
      await t.expectAccessible();
    });
  });

  testWidgets('the badge sits at the top end and hides at zero', (t) async {
    await _pumpShell(t);
    expect(find.text('0'), findsNothing);
    final badge = t.getCenter(find.text('4'));
    final initial = t.getCenter(
      find.descendant(
        of: find
            .ancestor(
              of: find.text('sitto'),
              matching: find.byType(GestureDetector),
            )
            .first,
        matching: find.text('s'),
      ),
    );
    expect(badge.dy, lessThan(initial.dy));
    expect(badge.dx, greaterThan(initial.dx));
  });

  testWidgets('the legend and "not confirmed" show only when something is', (
    t,
  ) async {
    await _pumpShell(t);
    expect(find.text(l10nEn.treeLegendStories), findsNothing);
    expect(find.text(l10nEn.treePendingPill), findsNothing);
    await _pumpShell(t, graph: _graph(pending: true));
    expect(find.text(l10nEn.treeLegendStories), findsOneWidget);
    // Move to the person at the end of the dashed line.
    await t.tap(find.byTooltip(l10nEn.treeSearchHint));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'khalSon');
    await t.pumpAndSettle();
    await t.tap(find.byType(AppListRow));
    await t.pumpAndSettle();
    // The pill and the legend's entry.
    expect(find.text(l10nEn.treePendingPill), findsNWidgets(2));
  });

  group('nobody added yet', () {
    testWidgets('invites to start, without search', (t) async {
      final router = await _pumpShell(t, graph: _empty());
      expect(find.text(l10nEn.family), findsWidgets);
      expect(find.text(l10nEn.treeEmptyTitle), findsOneWidget);
      expect(find.text(l10nEn.treeEmptyBody), findsOneWidget);
      expect(find.byTooltip(l10nEn.treeSearchHint), findsNothing);
      expect(find.byType(FamilyTreeCanvas), findsNothing);
      await t.tap(find.text(l10nEn.treeEmptyAction));
      await t.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.familyManage);
    });

    testWidgets('fits a small screen in Arabic', (t) async {
      await _pumpShell(
        t,
        graph: _empty(),
        size: const Size(320, 568),
        locale: const Locale('ar'),
      );
      expect(t.takeException(), isNull);
    });
  });

  group('header and search', () {
    testWidgets('a long family name ellipsizes and the counts stay', (t) async {
      await _pumpShell(t, name: _longName, size: const Size(320, 568));
      final counts = find.textContaining('4 stories');
      expect(counts, findsOneWidget);
      expect(t.getRect(counts).right, lessThanOrEqualTo(320));
      expect(t.takeException(), isNull);
      expect(find.byTooltip(l10nEn.inviteTitle), findsNothing);
    });

    Future<void> search(WidgetTester t, String text) async {
      await t.tap(find.byTooltip(l10nEn.treeSearchHint));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), text);
      await t.pumpAndSettle();
    }

    testWidgets('a tap outside closes it', (t) async {
      await _pumpShell(t);
      await search(t, 'sit');
      expect(find.byType(AppListRow), findsOneWidget);
      await t.tap(find.byTooltip(l10nEn.treeZoomOut));
      await t.pumpAndSettle();
      expect(find.byType(AppSearchField), findsNothing);
    });

    testWidgets('picking a person closes it and moves to them', (t) async {
      await _pumpShell(t);
      await search(t, 'khalSon');
      await t.tap(find.byType(AppListRow));
      await t.pumpAndSettle();
      expect(find.byType(AppSearchField), findsNothing);
      final at = t.getCenter(_node('khalSon'));
      expect(at.dx, closeTo(375 / 2, 40));
    });

    testWidgets('leaving the tab closes it', (t) async {
      final router = await _pumpShell(t);
      await search(t, 'sit');
      router.go(AppRoutes.settings);
      await t.pumpAndSettle();
      router.go(AppRoutes.family);
      await t.pumpAndSettle();
      expect(find.byType(AppSearchField), findsNothing);
    });

    testWidgets('results fit a small screen with the keyboard open', (t) async {
      await _pumpShell(t, size: const Size(320, 568));
      t.view.viewInsets = const FakeViewPadding(bottom: 260 * 2);
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      // Many names hold an "a": the card is capped at five and scrolls.
      await search(t, 'a');
      expect(find.byType(AppListRow).evaluate().length, lessThanOrEqualTo(5));
      expect(t.takeException(), isNull);
    });

    testWidgets('hostile input finds nobody and breaks nothing', (t) async {
      await _pumpShell(t);
      for (final text in ["'; drop table persons; --", '.*(', 'x' * 500]) {
        if (find.byType(TextField).evaluate().isEmpty) {
          await t.tap(find.byTooltip(l10nEn.treeSearchHint));
          await t.pumpAndSettle();
        }
        await t.enterText(find.byType(TextField), text);
        await t.pumpAndSettle();
        expect(find.text(l10nEn.treeSearchNone), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    });
  });
}

FamilyGraph _empty() =>
    FamilyGraph.build(persons: const [], relationships: const []);
