import 'dart:math' as math;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_glass.dart';
import 'package:family_stories/core/ui/app_pressable.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The tabs of [AppFloatingTabBar] (Record is the round button beside it).
enum FloatingTab { stories, family, settings }

/// Home's floating tab bar (spec 11, section 2.5): a glass capsule 16 from
/// the sides, 22 above the bottom edge (plus the safe area), 60 tall, with
/// Stories, Family and Settings, and the round terracotta Record button at
/// the end with a breathing ring. The bar is transparent around them, so
/// the list scrolls under both.
class AppFloatingTabBar extends StatelessWidget {
  const AppFloatingTabBar({
    required this.onTab,
    required this.onRecord,
    this.selected,
    super.key,
  });

  /// The highlighted tab; null while the Record tab is open.
  final FloatingTab? selected;
  final ValueChanged<FloatingTab> onTab;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final inset = MediaQuery.paddingOf(context).bottom;
    final bottom = AppDimens.floatingBarBottom + inset;
    final items = [
      (FloatingTab.stories, AdaptiveIcons.stories(context), s.stories),
      (FloatingTab.family, AdaptiveIcons.family(context), s.family),
      (FloatingTab.settings, AdaptiveIcons.settings(context), s.settingsTitle),
    ];
    return SizedBox(
      height: bottom + AppDimens.floatingBarHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(
            start: AppDimens.floatingBarSide,
            end: AppDimens.floatingBarEndInset,
            bottom: bottom,
            height: AppDimens.floatingBarHeight,
            child: GlassSurface(
              kind: GlassKind.bar,
              radius: BorderRadius.circular(AppDimens.floatingBarRadius),
              padding: EdgeInsets.symmetric(horizontal: AppDimens.sm),
              child: Row(
                children: [
                  for (final (tab, icon, label) in items)
                    Expanded(
                      child: _Item(
                        icon: icon,
                        label: label,
                        selected: selected == tab,
                        onTap: () => onTab(tab),
                      ),
                    ),
                ],
              ),
            ),
          ),
          PositionedDirectional(
            end: AppDimens.floatingBarSide,
            bottom: bottom,
            child: _RecordButton(onTap: onRecord),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final color = selected ? scheme.primary : context.hk.inkSoft;
    final pill = AppGlass.isLite(context)
        ? context.hk.oliveTint
        : scheme.primary.withValues(alpha: dark ? 0.16 : 0.10);
    final radius = BorderRadius.circular(AppDimens.floatingBarRadius);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: AppPressable(
        onTap: onTap,
        borderRadius: radius,
        color: selected ? pill : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.floatingTabHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: AppDimens.iconMd, color: color),
              SizedBox(height: AppDimens.xs),
              // The bar has a fixed height: past this the Arabic line no
              // longer fits under the icon.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.8,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.homeSmall(
                    arabic: arabic,
                    weight: selected ? FontWeight.w600 : FontWeight.w500,
                  ).copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The 60 terracotta Record button: a mic and a ring that breathes from 4
/// to 10 over 3.2 s (a still 4 ring with Reduce Motion).
class _RecordButton extends StatefulWidget {
  const _RecordButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<_RecordButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: AppMotion.breathe,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _breathe.stop();
    } else if (!_breathe.isAnimating) {
      _breathe.repeat();
    }
  }

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final size = AppDimens.floatingRecord;
    return Semantics(
      button: true,
      label: context.l10n.recordAStory,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _breathe,
        builder: (context, child) {
          final ring =
              AppDimens.recordRingMin +
              (AppDimens.recordRingMax - AppDimens.recordRingMin) *
                  math.sin(math.pi * _breathe.value);
          return DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: hk.recordTint, spreadRadius: ring),
                BoxShadow(
                  color: hk.record.withValues(alpha: 0.28),
                  blurRadius: AppDimens.recordShadowBlur,
                  offset: Offset(0, AppDimens.recordShadowDrop),
                ),
              ],
            ),
            child: child,
          );
        },
        child: AppPressable(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(size),
          color: hk.record,
          child: SizedBox.square(
            dimension: size,
            child: Icon(
              AdaptiveIcons.record(context),
              size: AppDimens.recordIcon,
              color: hk.onRecord,
            ),
          ),
        ),
      ),
    );
  }
}
