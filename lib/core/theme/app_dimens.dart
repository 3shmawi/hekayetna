import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Spacing, radii and sizes, scaled to the screen with flutter_screenutil.
/// Never hard-code paddings in widgets — use these.
///
/// The scale is the Design System `tokens.json`: spacing 4/8/12/16/24/32/48,
/// radii 8/14/22/pill, sizes targetMin 48, button 56, avatar 44, play 72,
/// record 96.
abstract final class AppDimens {
  /// The size of the design (Figma) frame the UI was drawn on.
  static const designSize = Size(375, 812);

  static double get xs => 4.w;
  static double get sm => 8.w;
  static double get md => 12.w;
  static double get lg => 16.w;
  static double get xl => 24.w;
  static double get xxl => 32.w;
  static double get xxxl => 48.w;

  static double get radiusSm => 8.r;
  static double get radiusMd => 14.r;
  static double get radiusLg => 22.r;
  static double get radiusPill => 999.r;

  /// Minimum tap target (WCAG): every interactive element is at least this.
  static double get targetMin => 48.r;

  /// Feed filter chips (`.fchip`).
  static double get chipHeight => 44.h;

  /// Topic tags in the person sheet (`.tchip`).
  static double get topicChipHeight => 40.h;

  static double get buttonHeight => 56.h;
  static double get avatar => 44.r;

  /// The person sheet portrait (artboard PersonSheet).
  static double get avatarLarge => 88.r;
  static double get radiusAvatarLarge => 24.r;
  static double get playButton => 72.r;
  static double get recordButton => 96.r;

  /// The record button's breathing halo.
  static double get recordHalo => 150.r;

  /// The live level meter (`.hk-wave` 260x48) and the status dot.
  static double get meterWidth => 260.w;
  static double get meterHeight => 48.h;
  static double get statusDot => 10.r;

  /// Space under the recording screen's two buttons.
  static double get recordBottom => 40.w;

  /// Tab bar (`.tabs`): 96 in all, 8 above, at least 28 below; 26px icons;
  /// the record button is 64 (4px border), 28px icon, raised by 28.
  static double get tabBarHeight => 96.h;
  static double get tabBarTop => 8.h;
  static double get tabBarBottom => 28.h;
  static double get tabMinWidth => 64.w;
  static double get tabIcon => 26.r;
  static double get tabRecord => 64.r;
  static double get recordIcon => 28.r;
  static double get recordRaise => 28.h;

  /// The feed's question card (`.prompt`) padding.
  static double get promptPadding => 20.w;

  static double get iconMd => 24.r;

  /// The story card's play glyph (`.hk-card__play svg`).
  static double get playIcon => 22.r;

  /// The consequence box's lock (`.hk-consequence`).
  static double get iconSm => 20.r;

  /// The avatar inside a person chip (`.hk-chip .hk-avatar`).
  static double get avatarChip => 38.r;

  /// Between the blocks of a story page and the save screen's sections.
  static double get section => 20.w;

  /// Bottom sheets (`showAppSheet`): the grab handle, the blur behind
  /// glass, and the most of the screen height they take.
  static double get grabWidth => 36.w;
  static double get grabHeight => 5.h;

  /// The solid person sheet (artboard Family `.sheet`): top radius 28, grab
  /// handle 40x5, and the 10px gap used between its buttons and chips.
  static double get radiusSheet => 28.r;
  static double get sheetGrabWidth => 40.w;
  static double get gap10 => 10.w;

  /// Family tree nodes (`.node .ph`): ring 3 (4 for "me") and the count
  /// badge (min 26).
  static double get treeRing => 3.r;
  static double get treeRingMe => 4.r;
  static double get treeBadge => 26.r;
  static double get treePillHeight => 26.h;
  static double get treeControl => 48.r;
  static double get treeChipHeight => 32.h;
  static const sheetBlur = 24.0;

  /// Subtle glass (bottom bar, sheets): blur strength and surface opacity.
  static const glassBlur = 18.0;
  static const glassOpacity = 0.82;

  /// Sheets sit higher: sheet text must keep WCAG contrast over the blur.
  static const sheetGlassOpacity = 0.92;
  static const sheetMaxShare = 0.9;

  /// The widest a settings row's value gets before it wraps.
  static double get settingsValue => 150.w;
}
