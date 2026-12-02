import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/consequence_box.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Who can listen (Design System `.hk-vis`): three option cards, each with a
/// radio, a name and one line of explanation, and under them one plain
/// sentence that says exactly who will hear it. Sharing is explicit
/// snapshots, never dynamic whole-family access.
class VisibilityPicker extends StatelessWidget {
  const VisibilityPicker({
    required this.value,
    required this.onChanged,
    required this.consequenceText,
    this.selectedPeople,
    super.key,
  });

  final StoryVisibility value;
  final ValueChanged<StoryVisibility> onChanged;

  /// e.g. "3 people can hear this: Mama, Omar, Nour."
  final String consequenceText;

  /// Shown right under the "Selected people" card while it is chosen: the
  /// chips to pick the people from.
  final Widget? selectedPeople;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final options = <(StoryVisibility, String, String)>[
      (
        StoryVisibility.onlyMe,
        s.visibilityOnlyMe,
        s.visibilityOnlyMeDescription,
      ),
      (
        StoryVisibility.selectedPeople,
        s.visibilitySelectedPeople,
        s.visibilitySelectedPeopleDescription,
      ),
      (
        StoryVisibility.wholeFamily,
        s.visibilityWholeFamily,
        s.visibilityWholeFamilyDescription,
      ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (option, label, description) in options) ...[
          VisibilityOptionCard(
            label: label,
            description: description,
            selected: value == option,
            hint: value == option ? consequenceText : null,
            onTap: () => onChanged(option),
          ),
          if (option == StoryVisibility.selectedPeople &&
              value == option &&
              selectedPeople != null) ...[
            SizedBox(height: AppDimens.md),
            selectedPeople!,
          ],
          SizedBox(height: AppDimens.md),
        ],
        ConsequenceBox(text: consequenceText),
      ],
    );
  }
}

enum StoryVisibility { onlyMe, selectedPeople, wholeFamily }

/// One `.hk-vis__opt` card: a radio, the name and its description.
class VisibilityOptionCard extends StatelessWidget {
  const VisibilityOptionCard({
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
    this.hint,
    super.key,
  });

  final String label;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  /// Read after the name when this option is the chosen one.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final radius = BorderRadius.circular(AppDimens.radiusLg);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      hint: hint ?? description,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            constraints: BoxConstraints(minHeight: AppDimens.targetMin),
            padding: EdgeInsets.all(AppDimens.lg),
            decoration: BoxDecoration(
              color: selected ? scheme.primaryContainer : scheme.surface,
              border: Border.all(
                color: selected ? scheme.primary : hk.line,
                width: 1.5,
              ),
              borderRadius: radius,
            ),
            child: ExcludeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsetsDirectional.only(top: AppDimens.xs / 2),
                    child: _Radio(selected: selected),
                  ),
                  SizedBox(width: AppDimens.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.w600,
                            height: 24 / 17,
                          ),
                        ),
                        SizedBox(height: AppDimens.xs),
                        Text(
                          description,
                          style: AppTextStyles.caption.copyWith(
                            color: hk.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.hk-vis__radio`: a 22px ring; the chosen one has a thick olive ring.
class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final size = AppDimens.iconMd - AppDimens.xs / 2;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : context.hk.inkSoft,
          width: selected ? size / 3 : 2,
        ),
      ),
    );
  }
}
