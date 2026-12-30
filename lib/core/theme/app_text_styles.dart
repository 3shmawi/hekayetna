import 'dart:math' as math;

import 'package:family_stories/core/theme/app_fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Every text style in the app, the Design System type scale. Colors come
/// from the theme, so these only define size, weight and line height.
/// Nothing is smaller than 15sp except [tabLabel] (12) and [countBadge]
/// (13), the two named exceptions; older family members are first-class.
/// The Home v2 styles below (`appName` … `newCount`) are the one other
/// place: 12 is the floor for those secondary lines (owner decision
/// 2026-12-04, spec 11), and they scale with the system text size.
abstract final class AppTextStyles {
  static TextStyle get display => TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: const [AppFonts.arabic],
    fontSize: 32.sp,
    fontWeight: FontWeight.w700,
    height: 40 / 32,
    letterSpacing: -0.32,
  );
  static TextStyle get headline => TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: const [AppFonts.arabic],
    fontSize: 26.sp,
    fontWeight: FontWeight.w700,
    height: 34 / 26,
  );

  /// Pushed-screen header title (`.top` with a back button): 700 21/28.
  static TextStyle get headerTitle => TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: const [AppFonts.arabic],
    fontSize: 21.sp,
    fontWeight: FontWeight.w700,
    height: 28 / 21,
  );
  static TextStyle get title => TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: const [AppFonts.arabic],
    fontSize: 21.sp,
    fontWeight: FontWeight.w600,
    height: 28 / 21,
  );
  static TextStyle get bodyLarge => TextStyle(fontSize: 19.sp, height: 30 / 19);
  static TextStyle get body => TextStyle(fontSize: 17.sp, height: 26 / 17);
  static TextStyle get label =>
      TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600, height: 22 / 16);
  static TextStyle get caption => TextStyle(fontSize: 15.sp, height: 21 / 15);

  /// Filter chips (`.fchip`): 500 15/20.
  static TextStyle get chip =>
      TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w500, height: 20 / 15);

  /// Small pill buttons (`.prompt a`): 600 15/20.
  static TextStyle get pillButton =>
      TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600, height: 20 / 15);

  /// The Record header's small line over the name: 400 12/17 (a secondary
  /// line, so the 12 floor applies).
  static TextStyle get whoHint => TextStyle(fontSize: 12.sp, height: 17 / 12);

  /// The narrator's name in the Record header: 600 16/23.
  static TextStyle get whoName =>
      TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600, height: 23 / 16);

  /// The Record header's topic pill: 600 14/20.
  static TextStyle get topicPill =>
      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, height: 20 / 14);

  /// Story tags (`.hk-tag`): 500 14/20, the named 14sp exception.
  static TextStyle get tag =>
      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500, height: 20 / 14);

  /// Section eyebrow (`.eyebrow`): 600 13/18, tracked, the named 13sp
  /// exception. Arabic uses [caption] at 15.
  static TextStyle get eyebrow => TextStyle(
    fontSize: 13.sp,
    fontWeight: FontWeight.w600,
    height: 18 / 13,
    letterSpacing: 13.sp * 0.06,
  );

  /// The recording timer: big, tabular figures so it doesn't jiggle.
  static TextStyle get timer => TextStyle(
    fontSize: 44.sp,
    fontWeight: FontWeight.w600,
    height: 52 / 44,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// The Record screen's timer: 600 56/64.
  static TextStyle get recordTimer => TextStyle(
    fontSize: 56.sp,
    fontWeight: FontWeight.w600,
    height: 64 / 56,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// The invite code on the Invite page: 700 28, wide and in even figures.
  static TextStyle get inviteCode => TextStyle(
    fontSize: 28.sp,
    fontWeight: FontWeight.w700,
    height: 40 / 28,
    letterSpacing: 28.sp * 0.12,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// The playback speed pill (`.hk-speed`): 600 14/20 in the design, 15 here
  /// (nothing below 15sp, see above).
  static TextStyle get speed =>
      TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600, height: 20 / 15);

  /// Tab bar labels, the named 12sp exception.
  static TextStyle get tabLabel =>
      TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, height: 16 / 12);

  /// Count badges (story counts), the named 13sp exception.
  static TextStyle get countBadge =>
      TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700);

  // Family map (spec 20). The map is drawn art, zoomed by the user, so its
  // labels follow the design's sizes (named exceptions to the 15sp floor).

  /// `.node .ph`: the initial inside a node, 700 24/24.
  static TextStyle get nodeInitial => TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: const [AppFonts.arabic],
    fontSize: 24.sp,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  /// A node's name: 600 14/20.
  static TextStyle get nodeName =>
      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, height: 20 / 14);

  /// A node's relation: 400 12/16.
  static TextStyle get nodeRelation =>
      TextStyle(fontSize: 12.sp, height: 16 / 12);

  /// The "not confirmed" label on a dashed rope: 600 12/16.
  static TextStyle get ropePill =>
      TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, height: 16 / 12);

  /// `.legend`: 500 13/18.
  static TextStyle get treeLegend =>
      TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w500, height: 18 / 13);

  // Home v2 (spec 11 -> 1. Tokens). Line heights differ per language, so
  // each style takes [arabic].

  static TextStyle _brand(bool arabic, double size, double en, double ar) =>
      TextStyle(
        fontFamily: arabic
            ? AppFonts.brandDisplayArabic
            : AppFonts.brandDisplay,
        fontFamilyFallback: arabic
            ? const [AppFonts.arabic]
            : const [AppFonts.brandDisplayArabic, AppFonts.arabic],
        fontSize: size.sp,
        fontWeight: FontWeight.w700,
        height: (arabic ? ar : en) / size,
        letterSpacing: arabic ? 0 : size.sp * -0.025,
      );

  static TextStyle _plain(
    bool arabic,
    double size,
    FontWeight weight,
    double en,
    double ar,
  ) => TextStyle(
    fontSize: size.sp,
    fontWeight: weight,
    height: (arabic ? ar : en) / size,
  );

  /// The app name (display font only here): 700 20, 26 en / 36 ar.
  static TextStyle appName({required bool arabic}) =>
      _brand(arabic, 20, 26, 36);

  /// The Family tab's title (display font, spec 20): 700 24, 30 / 42.
  static TextStyle tabTitle({required bool arabic}) =>
      _brand(arabic, 24, 30, 42);

  /// Home section titles (display font only here): 700 18, 24 / 34.
  static TextStyle sectionTitle({required bool arabic}) =>
      _brand(arabic, 18, 24, 34);

  /// Story card title: 600 16, 22 / 26.
  static TextStyle storyTitle({required bool arabic}) =>
      _plain(arabic, 16, FontWeight.w600, 22, 26);

  /// Narrator name: 600 14, 18 / 22.
  static TextStyle narratorName({required bool arabic}) =>
      _plain(arabic, 14, FontWeight.w600, 18, 22);

  /// Time on the voice strip: 600 14, 20 / 20, tabular figures.
  static TextStyle stripTime({required bool arabic}) => _plain(
    arabic,
    14,
    FontWeight.w600,
    20,
    20,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// Subtitle, people line, rail names, tab labels, "New" chip: 12 (the
  /// floor), 16 / 18.
  static TextStyle homeSmall({
    required bool arabic,
    FontWeight weight = FontWeight.w500,
  }) => _plain(arabic, 12, weight, 16, 18);

  /// "3 new" count at the end of a section title: 600 14, 20 / 24.
  static TextStyle newCount({required bool arabic}) =>
      _plain(arabic, 14, FontWeight.w600, 20, 24);

  /// The letter inside a 22 px person circle: 600 10 (decorative; the name
  /// is read next to it).
  static TextStyle dotInitial({required bool arabic}) =>
      _plain(arabic, 10, FontWeight.w600, 12, 14);

  /// Home body copy (the empty state's sentence): 400 14, 20 / 24.
  static TextStyle homeBody({required bool arabic}) =>
      _plain(arabic, 14, FontWeight.w400, 20, 24);

  /// Typed text in the search field: 400 16.
  static TextStyle searchInput({required bool arabic}) =>
      _plain(arabic, 16, FontWeight.w400, 22, 26);

  /// Search's "Cancel": 600 14.
  static TextStyle searchCancel({required bool arabic}) =>
      _plain(arabic, 14, FontWeight.w600, 20, 24);

  /// A person's name in Search's people card: 500 16.
  static TextStyle personName({required bool arabic}) =>
      _plain(arabic, 16, FontWeight.w500, 22, 26);

  /// The empty state's steps: 400 15, 20 / 24.
  static TextStyle homeStep({required bool arabic}) =>
      _plain(arabic, 15, FontWeight.w400, 20, 24);

  /// The letter in a 52 px people-rail circle: 700 18, 24 / 28.
  static TextStyle railInitial({required bool arabic}) =>
      _plain(arabic, 18, FontWeight.w700, 24, 28);

  // Elder mode (spec 08): the spec's sizes are minimums, so screen scaling
  // only ever makes them bigger. The system text size still applies.

  static TextStyle _elder(double size, FontWeight weight) => TextStyle(
    fontSize: math.max(size, size.sp),
    fontWeight: weight,
    height: 1.35,
  );

  static TextStyle get elderGreeting => _elder(30, FontWeight.w700);
  static TextStyle get elderButton => _elder(30, FontWeight.w700);
  static TextStyle get elderTitle => _elder(24, FontWeight.w700);
  static TextStyle get elderBody => _elder(22, FontWeight.w500);
  static TextStyle get elderHint => _elder(18, FontWeight.w400);
}
