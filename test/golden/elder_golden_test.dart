@Tags(['golden'])
library;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/elder/presentation/elder_home_view.dart';
import 'package:family_stories/features/elder/presentation/elder_listen_view.dart';
import 'package:family_stories/features/elder/presentation/elder_record_view.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

/// Elder mode (spec 08): home, listen, record and the share question, light and
/// dark, English and Arabic, and the home at 200 % text.
void main() {
  setUp(loadAppFonts);

  Widget home({required bool ar}) => ElderHomeView(
    name: ar ? 'تيتة فاطمة' : 'Sitto Fatma',
    gender: PersonGender.female.name,
    newStories: 3,
    question: ar ? 'إيه أول بيت فاكراه؟' : 'What is the first home you recall?',
    onTell: () {},
    onListen: () {},
    onTurnOff: () {},
  );

  Widget listen({required bool ar}) => ElderListenView(
    items: [
      ElderStoryItem(
        id: 'a',
        title: ar ? 'أول أم علي' : 'The first Om Ali',
        narrator: ar ? 'ستو' : 'Sitto',
        duration: const Duration(seconds: 154),
        isNew: true,
        playing: true,
        progress: 0.4,
      ),
      ElderStoryItem(
        id: 'b',
        title: ar ? 'بيت إسكندرية' : 'The house in Alexandria',
        narrator: ar ? 'ماما' : 'Mama',
        duration: const Duration(seconds: 65),
      ),
    ],
    onBack: () {},
    onTap: (_) {},
  );

  Widget record({required bool ar}) => ElderRecordView(
    gender: PersonGender.female.name,
    buttonState: RecordButtonState.paused,
    elapsed: const Duration(seconds: 75),
    question: ar ? 'إيه أول بيت فاكراه؟' : 'What is the first home you recall?',
    onToggle: () {},
    onDone: () {},
    onBack: () {},
  );

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget child, {
    required String locale,
    bool dark = false,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = const Size(750, 1624)
      ..devicePixelRatio = 2;
    tester.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      )
      ..textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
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
            home: child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/elder_$name.png'),
    );
  }

  for (final dark in [false, true]) {
    for (final locale in ['en', 'ar']) {
      final ar = locale == 'ar';
      final suffix = '${dark ? 'dark' : 'light'}_$locale';
      for (final entry in {
        'home': home(ar: ar),
        'listen': listen(ar: ar),
        'record': record(ar: ar),
        'share': ElderShareView(
          gender: PersonGender.female.name,
          onKeep: () {},
          onShare: () {},
        ),
      }.entries) {
        testWidgets('elder_${entry.key}_$suffix', (tester) async {
          await shoot(
            tester,
            '${entry.key}_$suffix',
            entry.value,
            locale: locale,
            dark: dark,
          );
        });
      }
    }
  }

  for (final locale in ['en', 'ar']) {
    testWidgets('elder home at 200% $locale', (tester) async {
      await shoot(
        tester,
        'home_large_$locale',
        home(ar: locale == 'ar'),
        locale: locale,
        textScale: 2,
      );
    });
  }
}
