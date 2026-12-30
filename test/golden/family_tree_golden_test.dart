@Tags(['golden'])
library;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_glass.dart';
import 'package:family_stories/features/family/domain/family_graph.dart';
import 'package:family_stories/features/family/presentation/family_tree_canvas.dart';
import 'package:family_stories/features/family/presentation/family_tree_page.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/family/domain/family_fixtures.dart';

/// The tree canvas at 100% and 60% zoom (spec 05, AC-4), and the family
/// map's screens: map, someone selected and nobody added yet (spec 20,
/// AC-7), light/dark x en/ar. These use the box test font, so they check structure only; the
/// real-font renders live in test/screenshot/shots.
/// Update with `flutter test --update-goldens test/golden/family_tree_golden_test.dart`
/// and look at every PNG.
FamilyGraph _graph() {
  final fam = bigFamily();
  return FamilyGraph.build(
    persons: fam.persons,
    relationships: fam.rels,
    meId: 'me',
    storiesByNarrator: {
      'sitto': [600, 300, 120],
      'mama': [60],
    },
  );
}

void main() {
  for (final zoom in const [1.0, 0.6]) {
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      for (final locale in const ['en', 'ar']) {
        final variant = 'tree_${(zoom * 100).round()}_${mode.name}_$locale';
        testWidgets(variant, (tester) async {
          tester.view
            ..physicalSize = const Size(375, 812) * 2
            ..devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          final controller = FamilyTreeController();
          await tester.pumpWidget(
            ScreenUtilInit(
              designSize: AppDimens.designSize,
              builder: (context, _) => MaterialApp(
                debugShowCheckedModeBanner: false,
                locale: Locale(locale),
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: mode,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: SafeArea(
                    child: FamilyTreeCanvas(
                      graph: _graph(),
                      controller: controller,
                      onTapPerson: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump();
          if (zoom != 1.0) {
            controller.zoomBy(zoom);
            await tester.pump();
          }
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/family/$variant.png'),
          );
        });
      }
    }
  }

  for (final screen in const ['overview', 'selected', 'empty']) {
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      for (final locale in const ['en', 'ar']) {
        final variant = 'map_${screen}_${mode.name}_$locale';
        testWidgets(variant, (tester) async {
          tester.view
            ..physicalSize = const Size(375, 812) * 2
            ..devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                familyGraphProvider.overrideWith(
                  (ref, _) async => screen == 'empty'
                      ? FamilyGraph.build(
                          persons: const [],
                          relationships: const [],
                        )
                      : _graph(),
                ),
                storyFeedProvider.overrideWith2(_Feed.new),
              ],
              child: ScreenUtilInit(
                designSize: AppDimens.designSize,
                builder: (context, _) => MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: Locale(locale),
                  theme: AppTheme.light,
                  darkTheme: AppTheme.dark,
                  themeMode: mode,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: Scaffold(
                    body: BrandBackground(
                      child: SafeArea(
                        child: FamilyTreePage(
                          spaceId: 's',
                          spaceName: 'Ashmawy',
                          onOpenPerson: (_) {},
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (screen == 'selected') {
            await tester.tap(
              find.byTooltip(
                locale == 'ar' ? 'اعرض العيلة كلها' : 'Show the whole family',
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('sitto').first);
            await tester.pumpAndSettle();
          }
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/family/$variant.png'),
          );
        });
      }
    }
  }
}

class _Feed extends StoryFeedNotifier {
  _Feed(super.filter);
  @override
  Future<List<Story>> build() async => const [];
}
