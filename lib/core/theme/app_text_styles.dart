import 'package:family_stories/core/theme/app_fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Every text style in the app, the Design System type scale. Colors come
/// from the theme, so these only define size, weight and line height.
/// Nothing is smaller than 15sp except [tabLabel] (12) and [countBadge]
/// (13), the two named exceptions; older family members are first-class.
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
}
