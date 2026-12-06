import 'package:flutter/material.dart';

/// The brand colors that have no `ColorScheme` role: the recording
/// terracotta, the gold accents, and the line/ink-soft/sand tokens in both
/// brightnesses. Read them with `context.hk` (app_theme.dart).
///
/// Values are the Design System `tokens.json` table, light and dark.
@immutable
class HekayetnaColors extends ThemeExtension<HekayetnaColors> {
  const HekayetnaColors({
    required this.record,
    required this.onRecord,
    required this.recordTint,
    required this.oliveTint,
    required this.gold,
    required this.goldTint,
    required this.line,
    required this.inkSoft,
    required this.sand,
    required this.fill,
    required this.onFill,
    required this.onGold,
  });

  /// Terracotta: recording only, so it always means "your voice is being
  /// kept".
  final Color record;
  final Color onRecord;

  /// The record halo and draft badges.
  final Color recordTint;

  /// Soft olive fill: selected pills, new-story badges.
  final Color oliveTint;

  /// Small accents only; never text on light.
  final Color gold;

  /// The demo band and "sample" tags.
  final Color goldTint;

  /// Borders and dividers (also `colorScheme.outlineVariant`).
  final Color line;

  /// Secondary text (also `colorScheme.onSurfaceVariant`).
  final Color inkSoft;

  /// Scaffold background.
  final Color sand;

  /// Primary button fill and its label color (dark mode keeps
  /// `colorScheme.primary` light for text and icons).
  final Color fill;
  final Color onFill;

  /// Text on [goldTint] (the demo band, "sample" tags): readable, unlike
  /// [gold], which is for small accents only.
  final Color onGold;

  static const light = HekayetnaColors(
    record: Color(0xFF9C4A21),
    onRecord: Color(0xFFFFFFFF),
    recordTint: Color(0xFFF3E1D6),
    oliveTint: Color(0xFFE4EEE8),
    gold: Color(0xFFC9A227),
    goldTint: Color(0xFFF5ECD0),
    line: Color(0xFFE3E0D8),
    inkSoft: Color(0xFF5E615C),
    sand: Color(0xFFF4F3EF),
    fill: Color(0xFF2F6150),
    onFill: Color(0xFFFFFFFF),
    onGold: Color(0xFF161513),
  );

  static const dark = HekayetnaColors(
    record: Color(0xFFE58A5A),
    onRecord: Color(0xFF2A1408),
    recordTint: Color(0xFF3A2418),
    oliveTint: Color(0xFF1E2E27),
    gold: Color(0xFFD9B84A),
    goldTint: Color(0xFF332B14),
    line: Color(0xFF2E2D2A),
    inkSoft: Color(0xFFA9ADA6),
    sand: Color(0xFF0F0F0E),
    fill: Color(0xFF8DC2AB),
    onFill: Color(0xFF0F241B),
    onGold: Color(0xFFF2F1EC),
  );

  @override
  HekayetnaColors copyWith({
    Color? record,
    Color? onRecord,
    Color? recordTint,
    Color? oliveTint,
    Color? gold,
    Color? goldTint,
    Color? line,
    Color? inkSoft,
    Color? sand,
    Color? fill,
    Color? onFill,
    Color? onGold,
  }) {
    return HekayetnaColors(
      record: record ?? this.record,
      onRecord: onRecord ?? this.onRecord,
      recordTint: recordTint ?? this.recordTint,
      oliveTint: oliveTint ?? this.oliveTint,
      gold: gold ?? this.gold,
      goldTint: goldTint ?? this.goldTint,
      line: line ?? this.line,
      inkSoft: inkSoft ?? this.inkSoft,
      sand: sand ?? this.sand,
      fill: fill ?? this.fill,
      onFill: onFill ?? this.onFill,
      onGold: onGold ?? this.onGold,
    );
  }

  @override
  HekayetnaColors lerp(HekayetnaColors? other, double t) {
    if (other is! HekayetnaColors) return this;
    return HekayetnaColors(
      record: Color.lerp(record, other.record, t)!,
      onRecord: Color.lerp(onRecord, other.onRecord, t)!,
      recordTint: Color.lerp(recordTint, other.recordTint, t)!,
      oliveTint: Color.lerp(oliveTint, other.oliveTint, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldTint: Color.lerp(goldTint, other.goldTint, t)!,
      line: Color.lerp(line, other.line, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
      sand: Color.lerp(sand, other.sand, t)!,
      fill: Color.lerp(fill, other.fill, t)!,
      onFill: Color.lerp(onFill, other.onFill, t)!,
      onGold: Color.lerp(onGold, other.onGold, t)!,
    );
  }
}
