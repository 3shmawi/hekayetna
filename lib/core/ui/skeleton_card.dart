import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Which shape a [SkeletonList] imitates.
enum SkeletonKind {
  /// A story card: avatar, two lines and a play button.
  story,

  /// A list row: avatar and two lines.
  row,

  /// The family map: a title, then people joined by lines.
  map,

  /// The story page: a portrait, the title, the player and its rows.
  storyPage,
}

/// A gradient sweep (line to surface to line, 1.2 s, repeating) over
/// [child]'s painted pixels. Static when the user reduces motion.
class Shimmer extends StatefulWidget {
  const Shimmer({required this.child, super.key});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return widget.child;
    final line = context.hk.line;
    final surface = Theme.of(context).colorScheme.surface;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          colors: [line, surface, line],
          stops: const [0.3, 0.5, 0.7],
          transform: _SlideTransform(_controller.value),
        ).createShader(bounds),
        child: child,
      ),
    );
  }
}

/// Slides a gradient from one full width before the box to one after it.
class _SlideTransform extends GradientTransform {
  const _SlideTransform(this.t);

  final double t;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final dx = bounds.width * (t * 2 - 1);
    return Matrix4.translationValues(
      textDirection == TextDirection.rtl ? -dx : dx,
      0,
      0,
    );
  }
}

/// A rounded placeholder bar or circle in the `line` color; wrap a group of
/// them in [Shimmer] to animate.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({required this.height, this.width, this.radius, super.key});

  final double? width;
  final double height;

  /// Corner radius; defaults to the small radius.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.hk.line,
        borderRadius: BorderRadius.circular(radius ?? AppDimens.radiusSm),
      ),
    );
  }
}

/// A loading placeholder in the shape of a card (Design System StateView:
/// skeletons, never a spinner).
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({this.lines = 2, this.trailing = false, super.key});

  final int lines;

  /// Adds the round play-button placeholder (the story card shape).
  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.all(AppDimens.lg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
        border: Border.all(color: context.hk.line),
      ),
      child: Shimmer(
        child: Row(
          children: [
            SkeletonBox(
              width: AppDimens.avatar,
              height: AppDimens.avatar,
              radius: AppDimens.avatar,
            ),
            SizedBox(width: AppDimens.md),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < lines; i++) ...[
                    if (i > 0) SizedBox(height: AppDimens.sm),
                    FractionallySizedBox(
                      widthFactor: i == 0 ? 0.9 : 0.6,
                      child: SkeletonBox(height: AppDimens.md),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing) ...[
              SizedBox(width: AppDimens.md),
              SkeletonBox(
                width: AppDimens.targetMin,
                height: AppDimens.targetMin,
                radius: AppDimens.targetMin,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A non-scrolling stack of [count] skeletons of one [kind].
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    this.count = 4,
    this.kind = SkeletonKind.story,
    super.key,
  });

  final int count;
  final SkeletonKind kind;

  @override
  Widget build(BuildContext context) {
    if (kind == SkeletonKind.map) return const _SkeletonMap();
    if (kind == SkeletonKind.storyPage) return const _SkeletonStoryPage();
    return ListView.separated(
      padding: EdgeInsets.all(AppDimens.lg),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      separatorBuilder: (_, _) => SizedBox(height: AppDimens.md),
      itemBuilder: (_, _) => switch (kind) {
        SkeletonKind.story => const SkeletonCard(trailing: true),
        SkeletonKind.row ||
        SkeletonKind.map ||
        SkeletonKind.storyPage => const _SkeletonRow(),
      },
    );
  }
}

class _SkeletonStoryPage extends StatelessWidget {
  const _SkeletonStoryPage();

  @override
  Widget build(BuildContext context) {
    Widget circle(double size) =>
        SkeletonBox(width: size, height: size, radius: size);
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: AppDimens.lg),
      child: Shimmer(
        child: Column(
          children: [
            circle(AppDimens.avatarLarge),
            SizedBox(height: AppDimens.lg),
            SkeletonBox(width: AppDimens.memoryHeight, height: AppDimens.xl),
            SizedBox(height: AppDimens.md),
            SkeletonBox(width: AppDimens.memoryWidth, height: AppDimens.md),
            SizedBox(height: AppDimens.section),
            SkeletonBox(
              width: double.infinity,
              height: AppDimens.storyWaveHeight,
            ),
            SizedBox(height: AppDimens.section),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                circle(AppDimens.keepButton),
                circle(AppDimens.skipButton),
                circle(AppDimens.transportPlay),
                circle(AppDimens.skipButton),
                circle(AppDimens.keepButton),
              ],
            ),
            SizedBox(height: AppDimens.section),
            SkeletonBox(
              width: double.infinity,
              height: AppDimens.buttonHeight * 2,
              radius: AppDimens.radiusLg,
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Row(
        children: [
          SkeletonBox(
            width: AppDimens.avatar,
            height: AppDimens.avatar,
            radius: AppDimens.avatar,
          ),
          SizedBox(width: AppDimens.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: 0.7,
                  child: SkeletonBox(height: AppDimens.md),
                ),
                SizedBox(height: AppDimens.sm),
                FractionallySizedBox(
                  widthFactor: 0.45,
                  child: SkeletonBox(height: AppDimens.md),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The family map's shape: two grandparents, two parents, two children. Drawn
/// at one size and scaled down to fit; the same in both directions.
class _SkeletonMap extends StatelessWidget {
  const _SkeletonMap();

  static const _width = 343.0;
  static const _height = 470.0;

  /// The centre of each person's circle.
  static const _people = [
    Offset(113, 120),
    Offset(230, 120),
    Offset(113, 260),
    Offset(230, 260),
    Offset(113, 400),
    Offset(230, 400),
  ];

  /// The lines between them, as boxes: couples, then down to the children.
  static const _lines = [
    Rect.fromLTWH(141, 119, 61, 3),
    Rect.fromLTWH(141, 259, 61, 3),
    Rect.fromLTWH(170, 120, 3, 70),
    Rect.fromLTWH(113, 189, 117, 3),
    Rect.fromLTWH(112, 190, 3, 42),
    Rect.fromLTWH(229, 190, 3, 42),
    Rect.fromLTWH(170, 260, 3, 70),
    Rect.fromLTWH(113, 329, 117, 3),
    Rect.fromLTWH(112, 330, 3, 42),
    Rect.fromLTWH(229, 330, 3, 42),
  ];

  static Widget _box(Rect r, {double? radius}) => Positioned.fromRect(
    rect: r,
    child: SkeletonBox(height: r.height, width: r.width, radius: radius),
  );

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Shimmer(
            child: SizedBox(
              width: _width,
              height: _height,
              child: Stack(
                textDirection: TextDirection.ltr,
                children: [
                  // Title and caption bars.
                  _box(const Rect.fromLTWH(121, 8, 101, 20)),
                  _box(const Rect.fromLTWH(91, 40, 161, 12)),
                  for (final line in _lines) _box(line, radius: 0),
                  for (final c in _people) ...[
                    _box(Rect.fromCircle(center: c, radius: 28), radius: 28),
                    _box(Rect.fromLTWH(c.dx - 34, c.dy + 34, 68, 10)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
