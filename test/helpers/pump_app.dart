import 'dart:convert';

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

extension PumpApp on WidgetTester {
  /// Pumps [widget] inside everything a screen expects: ScreenUtil, theme
  /// and localizations.
  /// The screen is a 375×812 phone (the design frame), so screen-scaled
  /// sizes in tests match real devices.
  Future<void> pumpApp(Widget widget, {Locale locale = const Locale('en')}) {
    view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(view.reset);
    return pumpWidget(
      AppUi.testWrap(
        ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp(
            locale: locale,
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: widget,
          ),
        ),
      ),
    );
  }
}

/// [child] with Reduce Motion on (`MediaQuery.disableAnimations`): no
/// repeating animation runs, so `pumpAndSettle` and `expectAccessible` can
/// finish on screens with loops (pulses, breathing, shimmer).
Widget withReducedMotion(Widget child) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child,
  ),
);

extension AccessibilityChecks on WidgetTester {
  /// Fails when the current screen breaks Android/iOS tap-target sizes,
  /// leaves a tappable element without a label, or has low text contrast.
  /// Call it in every screen's widget test (CLAUDE.md → UI rules).
  Future<void> expectAccessible() async {
    final handle = ensureSemantics();
    await pumpAndSettle();
    await expectLater(this, meetsGuideline(androidTapTargetGuideline));
    await expectLater(this, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(this, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(this, meetsGuideline(textContrastGuideline));
    handle.dispose();
  }
}

/// English strings, for finders: `find.text(l10nEn.settingsTitle)`.
final AppLocalizations l10nEn = lookupAppLocalizations(const Locale('en'));
final AppLocalizations l10nAr = lookupAppLocalizations(const Locale('ar'));

/// Real glyphs instead of the test font: every font in the app's font
/// manifest (the app's fonts, Material and Cupertino icons). Golden tests
/// call this in setUp so typography, Arabic shaping and icons are visible.
Future<void> loadAppFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}
