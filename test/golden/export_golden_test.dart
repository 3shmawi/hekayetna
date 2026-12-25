@Tags(['golden'])
library;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/export/data/story_exporter.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:family_stories/features/export/presentation/export_view.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

/// Spec 18, "Download our stories": before, while and after, in light and
/// dark, English and Arabic.
///
///   flutter test --update-goldens test/golden/export_golden_test.dart
final _plan = ExportPlan(
  stories: [
    for (var i = 0; i < 12; i++)
      Story(
        id: '$i',
        spaceId: 'sp',
        title: 't',
        visibility: StoryVisibility.family,
        audioPath: 'a',
        durationSeconds: 60,
        createdBy: 'me',
        createdAt: DateTime(2026),
      ),
  ],
  totalBytes: 48 * 1000 * 1000,
);

const _states = <String, ExportState>{
  'idle': ExportIdle(),
  'running': ExportRunning(done: 5, total: 12),
  'ready': ExportReady(path: 'a.zip', total: 12, missing: 2, shared: true),
  'stopped': ExportStopped(ExportFailure.noSpace, neededBytes: 90000000),
};

void main() {
  setUp(loadAppFonts);

  for (final MapEntry(key: name, value: state) in _states.entries) {
    for (final locale in ['en', 'ar']) {
      for (final dark in [false, true]) {
        final theme = dark ? 'dark' : 'light';
        testWidgets('export $name $locale $theme', (tester) async {
          tester.view
            ..physicalSize = const Size(1125, 2436)
            ..devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            AppUi.testWrap(
              ScreenUtilInit(
                designSize: AppDimens.designSize,
                builder: (context, _) => MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: Locale(locale),
                  theme: dark ? AppTheme.dark : AppTheme.light,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: ExportView(
                    plan: AsyncData(_plan),
                    state: state,
                    onStart: () {},
                    onCancel: () {},
                    onShare: () {},
                    onNew: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(ExportView),
            matchesGoldenFile('goldens/export_${name}_${locale}_$theme.png'),
          );
        });
      }
    }
  }
}
