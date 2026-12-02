import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

/// The Design System `.hk-consequence`: an olive-tint box with a lock and one
/// plain sentence saying who can hear a story ("3 people can hear this").
class ConsequenceBox extends StatelessWidget {
  const ConsequenceBox({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimens.lg,
          vertical: AppDimens.md,
        ),
        child: Row(
          children: [
            Icon(
              AdaptiveIcons.lock(context),
              size: AppDimens.iconSm,
              color: scheme.onPrimaryContainer,
            ),
            SizedBox(width: AppDimens.sm),
            Expanded(
              child: Text(
                text,
                style: AppTextStyles.caption.copyWith(
                  fontWeight: FontWeight.w500,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
