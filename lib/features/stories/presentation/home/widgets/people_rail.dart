import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/presentation/home/home_format.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// One person on the rail.
class RailPerson {
  const RailPerson({required this.id, required this.name, this.hasNew = false});

  final String id;
  final String name;

  /// Has stories newer than the last visit: gets the olive ring.
  final bool hasNew;
}

/// The people rail: "All", then everyone who narrated a story, most recent
/// first. 52 circles with initials, a name on one line (cut with "…"), an
/// olive ring for "has new stories". Selecting a person filters Home.
class PeopleRail extends StatelessWidget {
  const PeopleRail({
    required this.people,
    required this.selectedId,
    required this.onSelect,
    this.onPhoneOnly,
    this.onToggleOnPhone,
    super.key,
  });

  final List<RailPerson> people;

  /// The filtered person, or null for All.
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  /// The "On this phone" chip at the end of the rail (spec 14); null hides
  /// it.
  final bool? onPhoneOnly;
  final VoidCallback? onToggleOnPhone;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return Semantics(
      container: true,
      label: s.homeRailLabel,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: AppDimens.homeSide - AppDimens.xs,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _RailItem(
              key: const Key('rail_all'),
              label: s.homeRailAll,
              semanticsLabel: s.homeRailAll,
              selected: selectedId == null,
              hasNew: false,
              onTap: () => onSelect(null),
              all: true,
            ),
            for (final p in people)
              _RailItem(
                key: Key('rail_${p.id}'),
                label: p.name,
                semanticsLabel: p.hasNew ? s.homePersonHasNew(p.name) : p.name,
                selected: selectedId == p.id,
                hasNew: p.hasNew,
                onTap: () => onSelect(selectedId == p.id ? null : p.id),
              ),
            if (onPhoneOnly != null)
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: AppDimens.sm,
                  top: AppDimens.sm,
                ),
                child: AppChip(
                  key: const Key('rail_on_phone'),
                  style: AppChipStyle.filter,
                  label: s.onThisPhone,
                  selected: onPhoneOnly!,
                  onTap: () => onToggleOnPhone?.call(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.label,
    required this.semanticsLabel,
    required this.selected,
    required this.hasNew,
    required this.onTap,
    this.all = false,
    super.key,
  });

  final String label;
  final String semanticsLabel;
  final bool selected;
  final bool hasNew;
  final bool all;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final filled = all || selected;
    final ring = AppDimens.cardRing;
    return SizedBox(
      width: AppDimens.railItemWidth,
      child: Semantics(
        button: true,
        selected: selected,
        label: semanticsLabel,
        onTap: onTap,
        excludeSemantics: true,
        child: AppPressable(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          child: Padding(
            padding: EdgeInsetsDirectional.only(top: AppDimens.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: AppDimens.railCircle,
                  height: AppDimens.railCircle,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? scheme.primary : hk.oliveTint,
                    boxShadow: hasNew
                        ? [
                            BoxShadow(color: hk.sand, spreadRadius: ring),
                            BoxShadow(
                              color: scheme.primary,
                              spreadRadius: ring * 2,
                            ),
                          ]
                        : null,
                  ),
                  child: all
                      ? Icon(
                          AdaptiveIcons.waveform(context),
                          size: AppDimens.iconMd,
                          color: scheme.onPrimary,
                        )
                      : Text(
                          nameInitial(label),
                          style: AppTextStyles.railInitial(arabic: arabic)
                              .copyWith(
                                color: filled
                                    ? scheme.onPrimary
                                    : scheme.primary,
                              ),
                        ),
                ),
                SizedBox(height: AppDimens.sm - 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.homeSmall(arabic: arabic).copyWith(
                    color: selected ? scheme.primary : scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
