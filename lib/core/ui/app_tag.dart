import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// The Design System `.hk-tag`: a small sand pill with a line border, for a
/// topic or a narrator under a title. Not tappable.
class AppTag extends StatelessWidget {
  const AppTag(this.label, {this.textDirection, super.key});

  final String label;

  /// Direction of [label] when it is user-written text.
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: hk.sand,
        border: Border.all(color: hk.line),
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimens.md,
          vertical: AppDimens.xs,
        ),
        child: Text(
          label,
          textDirection: textDirection,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption.copyWith(
            fontWeight: FontWeight.w500,
            color: hk.inkSoft,
          ),
        ),
      ),
    );
  }
}
