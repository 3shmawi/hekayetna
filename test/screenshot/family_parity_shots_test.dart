@Tags(['golden'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/family/domain/family_graph.dart';
import 'package:family_stories/features/family/presentation/family_tree_page.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/family/presentation/person_sheet.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../features/family/domain/family_fixtures.dart';
import 'real_font_screens_test.dart' show loadRealFonts;

FamilyGraph _graph() {
  final fam = bigFamily();
  return FamilyGraph.build(
    persons: fam.persons,
    relationships: fam.rels,
    meId: 'me',
    storiesByNarrator: {
      'sitto': [154, 310, 402],
      'mama': [60],
    },
  );
}

GoRouter _router() => GoRouter(
  initialLocation: '/family',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) =>
          HomeShell(shell: shell, location: state.uri.path),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/stories', builder: (_, _) => const SizedBox()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/record', builder: (_, _) => const SizedBox()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/family',
              builder: (_, _) => const SafeArea(
                bottom: false,
                child: FamilyTreePage(
                  spaceId: 's',
                  spaceName: 'El-Sayed family',
                  onOpenPerson: _noop,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  ],
);

void _noop(String _) {}

Story _story(String id, String topic, String title, int seconds) => Story(
  id: id,
  spaceId: 's',
  title: title,
  visibility: StoryVisibility.family,
  audioPath: 'p/$id.wav',
  durationSeconds: seconds,
  createdBy: 'u',
  createdAt: DateTime(2026),
  narratorIds: const ['sitto'],
  topic: topic,
);

class _Feed extends StoryFeedNotifier {
  _Feed(super.filter);
  @override
  Future<List<Story>> build() async => [
    _story('a', 'childhood_first_home', 'The roof in Sayeda Zeinab', 310),
    _story('b', 'how_parents_met', 'How she met Giddu', 402),
    _story('c', 'funny_memories', 'The first Om Ali', 154),
  ];
}

Future<void> _loadCupertinoIcons() async {
  final config =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map<String, dynamic>;
  final pkg = (config['packages'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((p) => p['name'] == 'cupertino_icons');
  final root = Uri.parse(
    '${File('.dart_tool/package_config.json').absolute.uri.resolve(pkg['rootUri'] as String)}/',
  );
  final font = File.fromUri(root.resolve('assets/CupertinoIcons.ttf'));
  final loader = FontLoader('packages/cupertino_icons/CupertinoIcons')
    ..addFont(Future.value(ByteData.view(font.readAsBytesSync().buffer)));
  await loader.load();
}

/// The Family tab and the open person sheet at 390x844 on iOS and Android,
/// real fonts, compared by eye with the Family and PersonSheet artboards.
/// Regenerated on demand; not compared in CI.
void main() {
  setUp(() async {
    await loadRealFonts();
    await _loadCupertinoIcons();
  });
  for (final platform in const [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final (locale, dark, sheet) in const [
      ('en', false, false),
      ('ar', true, false),
      ('en', false, true),
      ('ar', true, true),
    ]) {
      final tone = dark ? 'dark' : 'light';
      final open = sheet ? '_sheet' : '';
      final shot = 'parity_family_${platform.name}_${tone}_$locale$open';
      testWidgets(shot, (tester) async {
        final ios = platform == TargetPlatform.iOS;
        tester.view
          ..physicalSize = const Size(390, 844) * 2
          ..devicePixelRatio = 2
          ..padding = FakeViewPadding(top: ios ? 88 : 48, bottom: ios ? 68 : 0)
          ..viewPadding = FakeViewPadding(
            top: ios ? 88 : 48,
            bottom: ios ? 68 : 0,
          );
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              // The previous Home (`home_v2` off); the new
              // one has its own tests.
              homeV2EnabledProvider.overrideWith((_) async => false),

              draftStoreProvider.overrideWithValue(MemoryDraftStore()),
              familyGraphProvider.overrideWith((ref, _) async => _graph()),
              familyTreeGraphEnabledProvider.overrideWith((ref) async => true),
              storyFeedProvider.overrideWith2(_Feed.new),
            ],
            child: AppUi.testWrap(
              ScreenUtilInit(
                designSize: AppDimens.designSize,
                builder: (context, _) => MaterialApp.router(
                  debugShowCheckedModeBanner: false,
                  locale: Locale(locale),
                  theme: (dark ? AppTheme.dark : AppTheme.light).copyWith(
                    platform: platform,
                  ),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  routerConfig: _router(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (sheet) {
          final ctx = tester.element(find.byType(FamilyTreePage));
          // ignore: unawaited_futures, completes only on close.
          showPersonSheet(ctx, graph: _graph(), personId: 'sitto');
          await tester.pumpAndSettle();
        }
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('shots/$shot.png'),
        );
      });
    }
  }
}
