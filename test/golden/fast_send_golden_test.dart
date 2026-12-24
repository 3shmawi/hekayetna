@Tags(['golden'])
library;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';
import '../helpers/send_sheet.dart';

/// Spec 13 (AC-7): the card while its story is being sent (R7Sending) and
/// the send sheet, in light and dark, English and Arabic.
///
///   flutter test --update-goldens test/golden/fast_send_golden_test.dart
void main() {
  setUp(loadAppFonts);

  void size(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // Nothing moves in a golden.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  Widget cards({required bool ar}) => Builder(
    builder: (context) => Scaffold(
      body: ListView(
        padding: EdgeInsets.all(AppDimens.lg),
        children: [
          for (final sending in [
            const CardSending(SendingPhase.preparing),
            const CardSending(SendingPhase.sending, progress: 0.4),
            const CardSending(SendingPhase.waiting),
            CardSending(SendingPhase.failed, onRetry: () {}),
            const CardSending(SendingPhase.sent),
          ])
            Padding(
              padding: EdgeInsets.only(bottom: AppDimens.md),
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
                sending: sending,
              ),
            ),
        ],
      ),
    ),
  );

  for (final dark in [false, true]) {
    for (final locale in ['en', 'ar']) {
      final suffix = '${dark ? 'dark' : 'light'}_$locale';

      testWidgets('fast_send_cards_$suffix', (tester) async {
        size(tester, const Size(375, 1460));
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
                home: cards(ar: locale == 'ar'),
              ),
            ),
          ),
        );
        await tester.pump();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/fast_send_cards_$suffix.png'),
        );
        await tester.pump(const Duration(seconds: 2)); // "Sent" fades
      });

      testWidgets('fast_send_sheet_$suffix', (tester) async {
        final h = SendSheetHarness();
        await h.setUp();
        size(tester, const Size(375, 812));
        await tester.pumpWidget(h.app(locale: Locale(locale), dark: dark));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/fast_send_sheet_$suffix.png'),
        );
      });
    }
  }
}
