import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Loading: five rail circles and three card shapes with the shimmer.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.loading,
      child: ExcludeSemantics(
        child: Shimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: AppDimens.homeSide - AppDimens.xs,
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < 5; i++)
                      SizedBox(
                        width: AppDimens.railItemWidth,
                        child: Center(
                          child: SkeletonBox(
                            width: AppDimens.railCircle,
                            height: AppDimens.railCircle,
                            radius: AppDimens.railCircle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: AppDimens.homeGap),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: AppDimens.homeSide),
                child: Column(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) SizedBox(height: AppDimens.md),
                      const _SkeletonStory(),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonStory extends StatelessWidget {
  const _SkeletonStory();

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      radius: BorderRadius.circular(AppDimens.cardRadius),
      padding: EdgeInsets.symmetric(
        horizontal: AppDimens.cardPadH,
        vertical: AppDimens.cardPadV,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkeletonBox(
                width: AppDimens.cardAvatar,
                height: AppDimens.cardAvatar,
                radius: AppDimens.cardAvatar,
              ),
              SizedBox(width: AppDimens.cardGapH),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      widthFactor: 0.5,
                      child: SkeletonBox(height: AppDimens.md),
                    ),
                    SizedBox(height: AppDimens.xs),
                    FractionallySizedBox(
                      widthFactor: 0.3,
                      child: SkeletonBox(height: AppDimens.sm),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppDimens.cardGap),
          FractionallySizedBox(
            widthFactor: 0.85,
            child: SkeletonBox(height: AppDimens.lg),
          ),
          SizedBox(height: AppDimens.cardGap),
          SkeletonBox(
            height: AppDimens.stripHeight,
            radius: AppDimens.radiusPill,
          ),
        ],
      ),
    );
  }
}
