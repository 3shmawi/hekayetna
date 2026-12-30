import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Spacing, radii and sizes, scaled to the screen with flutter_screenutil.
/// Never hard-code paddings in widgets — use these.
///
/// The scale is the Design System `tokens.json`: spacing 4/8/12/16/24/32/48,
/// radii 8/14/22/pill, sizes targetMin 48, button 50, avatar 44, play 64,
/// record 88.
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

  /// The Record header: the "who is telling" capsule, the topic pill (never
  /// under 56 and 48, also on small screens), the dashed ring when nobody is
  /// chosen, and the gap inside the pill.
  static double get whoHeight => math.max(56, 56.r);
  static double get whoRadius => 28.r;
  static double get topicPillHeight => math.max(48, 48.r);
  static double get whoRing => 1.5.r;
  static double get gap6 => 6.w;

  /// Feed filter chips (`.fchip`).
  static double get chipHeight => 44.h;

  /// Topic tags in the person sheet (`.tchip`).
  static double get topicChipHeight => 40.h;

  static double get buttonHeight => 50.h;
  static double get avatar => 44.r;

  /// The person sheet portrait (artboard PersonSheet).
  static double get avatarLarge => 88.r;

  /// The remembrance portrait (spec 09): the circle, its ring and the sand
  /// gap inside the ring.
  static double get portraitMemorial => 148.r;
  static const double portraitRing = 2;
  static double get portraitGap => 4.r;
  static double get radiusAvatarLarge => 24.r;
  static double get playButton => 64.r;
  static double get recordButton => 88.r;

  /// The story page's player (spec 22a): the waveform, then the transport
  /// row. The buttons are never under their size, also on small screens.
  static double get storyWaveHeight => 64.h;
  static double get speedPillWidth => math.max(52, 52.r);
  static double get speedPillHeight => math.max(48, 48.r);
  static double get skipButton => math.max(52, 52.r);
  static double get transportPlay => math.max(64, 64.r);
  static double get keepButton => math.max(48, 48.r);

  /// The record button's breathing halo.
  static double get recordHalo => 150.r;

  /// The live level meter (4 wide bars, 4 apart, up to 72 high; less on a
  /// short screen) and the status dot.
  static double get meterBarWidth => 4.w;
  static double get meterBarGap => 4.w;
  static double get meterHeight => 72.h;
  static double get meterMinHeight => 24.h;
  static double get statusDot => 10.r;

  /// Tab bar (`.tabs`): 96 in all, 8 above, at least 28 below; 24px icons;
  /// the record button is 58 (4px border), 24px icon, raised by 28.
  static double get tabBarHeight => 96.h;
  static double get tabBarTop => 8.h;
  static double get tabBarBottom => 28.h;
  static double get tabMinWidth => 64.w;
  static double get tabIcon => 24.r;
  static double get tabRecord => 58.r;
  static double get recordIcon => 24.r;
  static double get recordRaise => 28.h;

  /// The feed's question card (`.prompt`) padding.
  static double get promptPadding => 20.w;

  static double get iconMd => 22.r;

  /// The story card's play glyph (`.hk-card__play svg`).
  static double get playIcon => 20.r;

  /// The consequence box's lock (`.hk-consequence`).
  static double get iconSm => 18.r;

  /// The audience mark after a card's time (spec 16).
  static double get iconAudience => 14.r;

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

  /// Family map nodes (spec 20): the ring with and without stories, the
  /// halo of "me" and the selected person, and the count badge.
  static double get treeRing => 2.5.r;
  static double get treeRingNone => 2.r;
  static double get treeHalo => 5.r;
  static double get treeBadge => 22.r;
  static double get treePillHeight => 22.h;

  /// The map's control pill: never under 48, also on small screens.
  static double get treeToolWidth => math.max(52, 52.r);
  static double get treeToolHeight => math.max(48, 48.r);
  static double get treeToolsRadius => 24.r;
  static double get treeLegendHeight => math.max(34, 34.h);
  static double get treeLegendRadius => 16.r;

  /// The person sheet's portrait (spec 20).
  static double get avatarSheet => 56.r;
  static const sheetBlur = 24.0;

  /// Subtle glass (bottom bar, sheets): blur strength and surface opacity.
  static const glassBlur = 18.0;
  static const glassOpacity = 0.82;

  /// Sheets sit higher: sheet text must keep WCAG contrast over the blur.
  static const sheetGlassOpacity = 0.92;
  static const sheetMaxShare = 0.9;

  /// The widest a settings row's value gets before it wraps.
  static double get settingsValue => 150.w;

  // ---- Home v2 (spec 11; Home4 and Card boards) ----

  /// Gap between the blocks of Home and the Home side padding.
  static double get homeGap => 18.h;
  static double get homeSide => 16.w;

  /// The story card: radius 20, padding 12 (vertical) x 14, 10 between rows.
  static double get cardRadius => 20.r;
  static double get cardPadV => 12.h;
  static double get cardPadH => 14.w;
  static double get cardGap => 10.h;
  static double get cardGapH => 10.w;

  /// The narrator avatar on the card (ring 2 + 2 when new) and the "New"
  /// chip on its bottom edge.
  static double get cardAvatar => 36.r;
  static double get cardRing => 2.r;
  static double get newChipHeight => 18.h;

  /// The card's ⋯ button hangs 12 over the end padding and 3 over the top
  /// (design: margin -8 / -12 around a 48 button); the top row keeps room.
  static double get cardMoreTop => 9.h;
  static double get cardMoreEnd => 2.w;
  static double get cardMoreReserve => 46.w;
  static double get cardAvatarColumn => 48.w;

  /// The voice strip: 48 pill, 36 play button, 28 high waveform.
  static double get stripHeight => 48.h;
  static double get stripPlay => 36.r;
  static double get stripWave => 28.h;
  static double get stripPad => 16.w;
  static double get stripInset => 4.w;
  static const stripBars = 30;

  /// The people line: 22 circles overlapping by 6; name chips 30 high.
  static double get personDot => 22.r;
  static double get personOverlap => 6.w;
  static double get personChipHeight => 30.h;
  static double get personLineMin => 24.h;

  /// Header: app icon 44 (radius 12), the 48 add-family button.
  static double get homeIcon => 44.r;
  static double get homeIconRadius => 12.r;
  static double get addFamily => 48.r;

  /// The search pill and the people rail (52 circles, 72 wide items).
  static double get searchHeight => 44.h;

  /// The typed search field: never under 48, also on small screens.
  static double get searchFieldHeight => math.max(48, 48.r);
  static double get searchIcon => 20.r;

  /// The field's clear button as seen; its tap area is the field's height.
  static double get searchClear => 40.r;

  /// Search's people card: its rows and their avatar.
  static double get personRow => math.max(64, 64.r);
  static double get personRowAvatar => 40.r;
  static double get railCircle => 52.r;
  static double get railItemWidth => 72.w;

  /// The floating tab bar: 16 from the sides, 22 from the bottom, 60 tall,
  /// radius 30; the Record circle is 60; the capsule leaves 86 at the end.
  static double get floatingBarHeight => 60.h;
  static double get floatingBarSide => 16.w;
  static double get floatingBarBottom => 22.h;
  static double get floatingBarRadius => 30.r;
  static double get floatingBarEndInset => 86.w;
  static double get floatingRecord => 60.r;
  static double get floatingTabHeight => 50.h;

  /// The Record button's breathing ring (4 to 10) and drop shadow.
  static double get recordRingMin => 4.r;
  static double get recordRingMax => 10.r;
  static double get recordShadowBlur => 24.r;
  static double get recordShadowDrop => 10.h;

  /// The preview's menu (250 wide, 48 high rows, radius 16).
  static double get menuWidth => 250.w;
  static double get menuRow => 48.h;
  static double get menuRadius => 16.r;

  /// The story preview: blur 18, card from 96 below the top, 40 avatar.
  static const previewBlur = 18.0;
  static double get previewTop => 40.h;
  static double get previewAvatar => 40.r;
  static double get previewShadow => 60.r;
  static const previewMenuBlur = 30.0;

  /// The empty state's mic circle (72) and numbered step circles (28).
  static double get emptyIcon => 72.r;
  static double get stepCircle => 28.r;

  // ---- Elder mode (spec 08). The spec's sizes are minimums: they scale up
  // on big screens and never down on small ones. ----

  static double get elderTarget => math.max(72, 72.r);
  static double get elderAvatar => math.max(64, 64.r);
  static double get elderTell => math.max(250, 250.h);
  static double get elderListen => math.max(200, 200.h);
  static double get elderIcon => math.max(72, 72.r);
  static double get elderProgress => math.max(10, 10.h);
  static const Duration elderLongPress = Duration(seconds: 2);

  /// A memory card on Home (spec 15): 148 x 188, taller with large text.
  static double get memoryWidth => 148.w;
  static double get memoryHeight => 188.h;

  /// The glass mini player above the floating tab bar.
  static double get miniPlayerRadius => 26.r;
}
