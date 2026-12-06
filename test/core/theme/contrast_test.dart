import 'dart:math' as math;

import 'package:family_stories/core/theme/app_colors.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/theme/hekayetna_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

double _channel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

/// WCAG 2.x relative luminance.
double luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

/// WCAG 2.x contrast ratio, 1..21.
double contrast(Color a, Color b) {
  final la = luminance(a);
  final lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Spec 11 → 1. Tokens: every text pair passes WCAG AA, and the theme
/// matches the spec table.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    binding.platformDispatcher.views.first
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(binding.platformDispatcher.views.first.reset);
  });

  Future<ThemeData> build(WidgetTester t, ThemeData Function() f) async {
    late ThemeData theme;
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (context, _) {
          theme = f();
          return const SizedBox();
        },
      ),
    );
    return theme;
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: text pairs pass AA (4.5:1)', (tester) async {
      final theme = await build(
        tester,
        () => dark ? AppTheme.dark : AppTheme.light,
      );
      final s = theme.colorScheme;
      final hk = theme.extension<HekayetnaColors>()!;
      final pairs = <String, (Color, Color)>{
        'ink on sand': (s.onSurface, hk.sand),
        'ink on surface': (s.onSurface, s.surface),
        'inkSoft on sand': (hk.inkSoft, hk.sand),
        'inkSoft on surface': (hk.inkSoft, s.surface),
        'olive on sand': (s.primary, hk.sand),
        'olive on surface': (s.primary, s.surface),
        'olive on oliveTint': (s.primary, hk.oliveTint),
        'inkSoft on oliveTint': (hk.inkSoft, hk.oliveTint),
        'onOlive on olive': (hk.onFill, hk.fill),
        'onTerracotta on terracotta': (hk.onRecord, hk.record),
        'ink on terracottaTint': (s.onSurface, hk.recordTint),
      };
      for (final e in pairs.entries) {
        final ratio = contrast(e.value.$1, e.value.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$name ${e.key}: ${ratio.toStringAsFixed(2)}',
        );
      }
    });

    testWidgets('$name: theme matches the spec table', (tester) async {
      final theme = await build(
        tester,
        () => dark ? AppTheme.dark : AppTheme.light,
      );
      final s = theme.colorScheme;
      final hk = theme.extension<HekayetnaColors>()!;
      Color c(int light, int darkV) => Color(dark ? darkV : light);
      expect(hk.sand, c(0xFFF4F3EF, 0xFF0F0F0E));
      expect(s.surface, c(0xFFFFFFFF, 0xFF1A1A18));
      expect(hk.line, c(0xFFE3E0D8, 0xFF2E2D2A));
      expect(s.onSurface, c(0xFF161513, 0xFFF2F1EC));
      expect(hk.inkSoft, c(0xFF5E615C, 0xFFA9ADA6));
      expect(s.primary, c(0xFF2F6150, 0xFF8DC2AB));
      expect(hk.onFill, c(0xFFFFFFFF, 0xFF0F241B));
      expect(hk.oliveTint, c(0xFFE4EEE8, 0xFF1E2E27));
      expect(hk.record, c(0xFF9C4A21, 0xFFE58A5A));
      expect(hk.onRecord, c(0xFFFFFFFF, 0xFF2A1408));
      expect(hk.recordTint, c(0xFFF3E1D6, 0xFF3A2418));
    });
  }

  test('AppColors light matches the spec table', () {
    expect(AppColors.oliveTint, HekayetnaColors.light.oliveTint);
    expect(AppColors.olive, HekayetnaColors.light.fill);
    expect(AppColors.terracottaTint, HekayetnaColors.light.recordTint);
  });
}
