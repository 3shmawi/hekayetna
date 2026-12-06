import 'dart:ui' show ImageFilter;

import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Which glass recipe a [GlassSurface] uses.
enum GlassKind {
  /// Story cards and search pill.
  card,

  /// The floating tab bar.
  bar,
}

/// Glass values from spec 11 (fill, border, blur, saturation) per theme.
@immutable
class AppGlass {
  const AppGlass({
    required this.fill,
    required this.border,
    required this.blurSigma,
    required this.saturation,
  });

  /// Glass for cards: white 62 % / #262623 55 %, blur 22, saturation 1.7.
  factory AppGlass.card(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppGlass(
      fill: dark ? const Color(0x8C262623) : const Color(0x9EFFFFFF),
      border: dark ? const Color(0x17FFFFFF) : const Color(0xBFFFFFFF),
      blurSigma: 22,
      saturation: 1.7,
    );
  }

  /// Glass for the tab bar: white 66 % / #262623 60 %, blur 24, sat. 1.8.
  factory AppGlass.bar(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppGlass(
      fill: dark ? const Color(0x99262623) : const Color(0xA8FFFFFF),
      border: dark ? const Color(0x1AFFFFFF) : const Color(0xCCFFFFFF),
      blurSigma: 24,
      saturation: 1.8,
    );
  }

  /// Glass for the long-press preview menu: white 82 % / #2C2C29 82 %,
  /// blur from `AppDimens.previewMenuBlur`, saturation 1.8.
  factory AppGlass.menu(BuildContext context, {required double blurSigma}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppGlass(
      fill: dark ? const Color(0xD12C2C29) : const Color(0xD1FFFFFF),
      border: const Color(0x00000000),
      blurSigma: blurSigma,
      saturation: 1.8,
    );
  }

  /// The dim behind the long-press preview: black 18 % light, 45 % dark.
  static Color scrim(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0x73000000)
      : const Color(0x2E000000);

  /// Lite mode: Increase Contrast. (The `AppUi.isLite` switch described in
  /// docs/design.md is not in the code yet.)
  static bool isLite(BuildContext context) =>
      MediaQuery.highContrastOf(context);

  final Color fill;
  final Color border;
  final double blurSigma;

  /// 1 = unchanged, 1.7 = 170 %.
  final double saturation;

  /// The backdrop filter: blur, then saturation.
  ImageFilter get filter => ImageFilter.compose(
    outer: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
    inner: ColorFilter.matrix(saturationMatrix(saturation)),
  );

  /// The 4x5 colour matrix for a CSS-style `saturate(s)`.
  static List<double> saturationMatrix(double s) {
    const r = 0.2126;
    const g = 0.7152;
    const b = 0.0722;
    return <double>[
      r + (1 - r) * s, g - g * s, b - b * s, 0, 0, //
      r - r * s, g + (1 - g) * s, b - b * s, 0, 0, //
      r - r * s, g - g * s, b + (1 - b) * s, 0, 0, //
      0, 0, 0, 1, 0,
    ];
  }
}

/// A glass panel: clip, backdrop blur and saturation, translucent fill and
/// a 1 px border. In lite mode: a solid surface with a `line` border and no
/// blur.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    required this.radius,
    this.kind = GlassKind.card,
    this.padding,
    super.key,
  });

  final Widget child;
  final BorderRadius radius;
  final GlassKind kind;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final inner = padding == null
        ? child
        : Padding(padding: padding!, child: child);
    if (AppGlass.isLite(context)) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: radius,
          border: Border.all(color: context.hk.line),
        ),
        child: ClipRRect(borderRadius: radius, child: inner),
      );
    }
    final glass = kind == GlassKind.card
        ? AppGlass.card(context)
        : AppGlass.bar(context);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: glass.filter,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: glass.fill,
            borderRadius: radius,
            border: Border.all(color: glass.border),
          ),
          child: inner,
        ),
      ),
    );
  }
}

/// The Home brand background: three soft radial gradients (olive,
/// terracotta, olive) over `sand`. Lite mode: plain sand.
class BrandBackground extends StatelessWidget {
  const BrandBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final sand = ColoredBox(color: hk.sand, child: const SizedBox.expand());
    if (AppGlass.isLite(context)) {
      return Stack(children: [sand, child]);
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final olive = Theme.of(context).colorScheme.primary;
    final terracotta = hk.record;
    return Stack(
      children: [
        sand,
        _blob(olive, dark ? 0.24 : 0.18, Alignment.topLeft, 1.2),
        _blob(terracotta, dark ? 0.16 : 0.12, const Alignment(1, -0.3), 0.9),
        _blob(olive, dark ? 0.14 : 0.12, const Alignment(-0.4, 1), 1),
        child,
      ],
    );
  }

  static Widget _blob(Color color, double alpha, Alignment center, double r) =>
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: center,
              radius: r,
              colors: [
                color.withValues(alpha: alpha),
                color.withValues(alpha: 0),
              ],
              stops: const [0, 0.6],
            ),
          ),
        ),
      );
}
