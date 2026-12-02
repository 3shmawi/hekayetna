import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The three main tabs (artboard Main, `.tabs` in hk.css): Stories ·
/// [Record] · Family. The bar is 96 high including the bottom inset
/// (padding 8 / 24 / 28), frosted (blur 18, `glass` = surface at 82%) with a
/// 1px `line` border on top, three equal columns. Labels are 600 12/16,
/// `ink-soft`, `olive` when selected, over a 26px icon.
///
/// The centre item (`.tab-rec`) is a 64px terracotta circle with a 28px mic
/// icon, a 4px `sand` border and `shadow-record`, raised 28px so it crosses
/// the bar's top line. One look on iOS and Android.
class AppTabBar extends StatelessWidget {
  const AppTabBar({required this.currentIndex, required this.onTap, super.key});

  final int currentIndex;

  /// Tapping the current tab pops to its root (the caller keeps goBranch's
  /// `initialLocation` behaviour).
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final inset = MediaQuery.paddingOf(context).bottom;
    final items = [
      (AdaptiveIcons.stories(context), s.stories, s.stories),
      (AdaptiveIcons.record(context), s.record, s.recordAStory),
      (AdaptiveIcons.family(context), s.family, s.family),
    ];
    // 96 in total: 8 above, the content row, and the bottom inset (at
    // least the design's 28, which stands for the home indicator).
    final top = AppDimens.tabBarTop;
    final bottomPad = math.max(inset, AppDimens.tabBarBottom);
    final contentHeight = math.max(
      AppDimens.targetMin,
      AppDimens.tabBarHeight - top - bottomPad,
    );
    final raise = AppDimens.recordRaise;
    final recordSize = AppDimens.tabRecord;
    // A grid row centres the record's margin box (64 - 28 high); its border
    // box therefore starts `raise` above that box.
    final recordTop = top + (contentHeight - (recordSize - raise)) / 2 - raise;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: AppDimens.glassBlur,
              sigmaY: AppDimens.glassBlur,
            ),
            child: Container(
              height: top + contentHeight + bottomPad,
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: AppDimens.glassOpacity),
                border: Border(top: BorderSide(color: context.hk.line)),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(
                AppDimens.xl,
                top,
                AppDimens.xl,
                bottomPad,
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: i == 1
                          // The centre cell stays empty: the record circle
                          // floats above it (and above the border).
                          ? const SizedBox()
                          : Center(
                              child: _Tab(
                                icon: items[i].$1,
                                label: items[i].$2,
                                semanticsLabel: items[i].$3,
                                selected: currentIndex == i,
                                onTap: () => onTap(i),
                              ),
                            ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: recordTop,
          child: _RecordTab(
            icon: items[1].$1,
            semanticsLabel: items[1].$3,
            onTap: () => onTap(1),
          ),
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String semanticsLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: AppDimens.tabMinWidth,
            minHeight: AppDimens.targetMin,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: AppDimens.tabIcon, color: color),
              SizedBox(height: AppDimens.xs / 2),
              ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTextStyles.tabLabel.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordTab extends StatelessWidget {
  const _RecordTab({
    required this.icon,
    required this.semanticsLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: AppDimens.tabRecord,
          height: AppDimens.tabRecord,
          // 64 border-box: a 4px sand border around the terracotta circle;
          // `shadow-record` goes under the button.
          padding: EdgeInsets.all(AppDimens.xs),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: hk.sand,
            boxShadow: AppTheme.recordShadow,
          ),
          child: Container(
            decoration: BoxDecoration(shape: BoxShape.circle, color: hk.record),
            child: Icon(icon, size: AppDimens.recordIcon, color: hk.onRecord),
          ),
        ),
      ),
    );
  }
}
