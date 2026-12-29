import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_skeleton.dart';
import 'package:flutter/material.dart';

/// Home before the space and the flag are known (the first open): the page's
/// shape with the shimmer, laid out like the loading HomeView so nothing
/// jumps when it takes over.
class HomeLoadingView extends StatelessWidget {
  const HomeLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    final side = EdgeInsets.symmetric(horizontal: AppDimens.homeSide);
    return Material(
      type: MaterialType.transparency,
      child: BrandBackground(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Said once, by HomeSkeleton's loading label.
                ExcludeSemantics(
                  child: Shimmer(
                    child: Column(
                      children: [
                        Padding(
                          padding: side.copyWith(top: AppDimens.sm),
                          child: const _Header(),
                        ),
                        Padding(
                          padding: side.copyWith(
                            top: AppDimens.homeGap - AppDimens.xs,
                          ),
                          child: SizedBox(
                            height: AppDimens.targetMin,
                            child: Center(
                              child: SkeletonBox(
                                height: AppDimens.searchHeight,
                                radius: AppDimens.radiusPill,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: AppDimens.homeGap),
                const HomeSkeleton(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The app icon, the name over the family's, and the add-family button.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SkeletonBox(
          width: AppDimens.homeIcon,
          height: AppDimens.homeIcon,
          radius: AppDimens.homeIconRadius,
        ),
        SizedBox(width: AppDimens.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(
                widthFactor: 0.5,
                child: SkeletonBox(height: AppDimens.lg),
              ),
              SizedBox(height: AppDimens.xs),
              FractionallySizedBox(
                widthFactor: 0.35,
                child: SkeletonBox(height: AppDimens.md),
              ),
            ],
          ),
        ),
        SizedBox(width: AppDimens.md),
        SkeletonBox(
          width: AppDimens.addFamily,
          height: AppDimens.addFamily,
          radius: AppDimens.addFamily,
        ),
      ],
    );
  }
}
