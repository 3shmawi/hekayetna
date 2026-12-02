@Tags(['golden'])
library;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'real_font_screens_test.dart' show loadRealFonts, scenes;
import 'story_pushed_route_test.dart' show loadCupertinoIcons;

/// Real-font shots of the story and recording screens on iOS and Android,
/// next to the Design System artboards (docs/design.md). Output:
/// test/screenshot/shots/parity_*.png. Not compared in CI.
void main() {
  setUp(() async {
    await loadRealFonts();
    await loadCupertinoIcons();
  });

  final cases = <({String scene, String locale, bool dark, TargetPlatform p})>[
    for (final p in [TargetPlatform.iOS, TargetPlatform.android])
      for (final scene in ['story_detail', 'record_recording', 'record_paused'])
        (scene: scene, locale: 'en', dark: false, p: p),
    for (final scene in [
      'story_detail_ar_content',
      'record_recording',
      'record_paused',
    ])
      (scene: scene, locale: 'ar', dark: true, p: TargetPlatform.iOS),
  ];
  for (final c in cases) {
    final tag = '${c.locale}${c.dark ? '_dark' : ''}_${c.p.name}';
    testWidgets('${c.scene} · $tag', (tester) async {
      tester.view
        ..physicalSize = const Size(375, 812) * 2
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(c.locale),
            theme: (c.dark ? AppTheme.dark : AppTheme.light).copyWith(
              platform: c.p,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: scenes[c.scene]!(),
          ),
        ),
      );
      if (c.scene == 'record_recording') {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
      } else {
        await tester.pumpAndSettle();
      }
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/parity_${c.scene}_$tag.png'),
      );
    });
  }
}
