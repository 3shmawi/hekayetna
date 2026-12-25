@Tags(['golden'])
library;

import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/settings/presentation/storage_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

/// Spec 14: Settings › Storage and the card of a story on this phone, in
/// light and dark, English and Arabic.
///
///   flutter test --update-goldens test/golden/offline_golden_test.dart
void main() {
  setUp(loadAppFonts);

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    required Size size,
    required String locale,
    required bool dark,
  }) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      AppUi.testWrap(
        ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(locale),
            theme: dark ? AppTheme.dark : AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: home,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    for (final locale in ['en', 'ar']) {
      final suffix = '${dark ? 'dark' : 'light'}_$locale';
      final ar = locale == 'ar';

      testWidgets('storage_$suffix', (tester) async {
        await pump(
          tester,
          StorageView(
            shelf: const AsyncData(
              AudioShelf(ownBytes: 900000000, keptBytes: 300000000),
            ),
            limit: StorageLimit.gb1,
            policy: DownloadPolicy.wifi,
            onLimitChanged: (_) {},
            onPolicyChanged: (_) {},
            onKeepEverything: (_) {},
            onRemoveDownloaded: () {},
          ),
          size: const Size(375, 812),
          locale: locale,
          dark: dark,
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/storage_$suffix.png'),
        );
      });

      testWidgets('on_phone_card_$suffix', (tester) async {
        await pump(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: Padding(
                padding: EdgeInsets.all(AppDimens.lg),
                child: HomeStoryCard(
                  title: ar ? 'أول أم علي' : 'The first Om Ali',
                  narratorName: ar ? 'ستو فاطمة' : 'Sitto Fatma',
                  subtitle: ar ? 'النهارده' : 'Today',
                  durationSeconds: 251,
                  heights: [for (var i = 0; i < 40; i++) 0.2 + (i % 7) / 10],
                  people: const [],
                  onPlay: () {},
                  onOpen: () {},
                  onMore: () {},
                  onLongPress: () {},
                  onPhone: true,
                ),
              ),
            ),
          ),
          size: const Size(375, 812),
          locale: locale,
          dark: dark,
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/on_phone_card_$suffix.png'),
        );
      });
    }
  }
}
