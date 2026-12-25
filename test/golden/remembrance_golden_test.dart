@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';
import '../helpers/remembrance.dart';

/// Spec 09: the remembrance page on an anniversary, in light and dark,
/// English and Arabic, for a man and a woman, and twice with a photo.
///
///   flutter test --update-goldens test/golden/remembrance_golden_test.dart
void main() {
  setUp(loadAppFonts);

  /// A plain drawn "photo": two flat colours.
  Future<ImageProvider> photo(WidgetTester tester) async {
    final bytes = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..drawColor(const Color(0xFF8A7B66), BlendMode.src)
        ..drawCircle(
          const Offset(100, 90),
          50,
          Paint()..color = const Color(0xFFE8DCC8),
        );
      final image = await recorder.endRecording().toImage(200, 200);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    return MemoryImage(bytes!);
  }

  Future<void> shot(
    WidgetTester tester,
    String name, {
    required String locale,
    required bool dark,
    required PersonGender gender,
    bool withPhoto = false,
  }) async {
    const size = Size(375, 1000);
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final ar = locale == 'ar';
    final female = gender == PersonGender.female;
    final image = withPhoto ? await photo(tester) : null;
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
            home: RemembranceView(
              person: remembered(
                gender: gender,
                name: female
                    ? (ar ? 'ستو أمينة' : 'Sitto Amina')
                    : (ar ? 'جدو محمود' : 'Giddu Mahmoud'),
              ),
              stories: AsyncData([
                story('1', title: ar ? 'أول أم علي' : 'The first Om Ali'),
                story('2', title: ar ? 'البيت في شبرا' : 'The house in Shubra'),
                story(
                  '3',
                  title: ar ? 'كان بيصحى بدري' : 'Always up early',
                  narrators: const ['mama'],
                  people: const ['giddu'],
                ),
              ]),
              personNames: {'mama': ar ? 'ماما' : 'Mama'},
              anniversary: (years: 5, isToday: true),
              photo: image,
              onPlayVoice: (_) {},
              onPlayStory: (_) {},
              onAddMemory: () {},
              onSeeAll: () {},
              onEdit: () {},
              onDetails: () {},
            ),
          ),
        ),
      ),
    );
    if (image != null) {
      await tester.runAsync(
        () =>
            precacheImage(image, tester.element(find.byType(RemembranceView))),
      );
    }
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/remembrance_$name.png'),
    );
  }

  for (final dark in [false, true]) {
    for (final locale in ['en', 'ar']) {
      for (final gender in PersonGender.values) {
        final name = '${gender.name}_${dark ? 'dark' : 'light'}_$locale';
        testWidgets(name, (tester) async {
          await shot(tester, name, locale: locale, dark: dark, gender: gender);
        });
      }
    }
  }

  testWidgets('with a photo, light en', (tester) async {
    await shot(
      tester,
      'photo_light_en',
      locale: 'en',
      dark: false,
      gender: PersonGender.male,
      withPhoto: true,
    );
  });

  testWidgets('with a photo, dark ar', (tester) async {
    await shot(
      tester,
      'photo_dark_ar',
      locale: 'ar',
      dark: true,
      gender: PersonGender.female,
      withPhoto: true,
    );
  });
}
