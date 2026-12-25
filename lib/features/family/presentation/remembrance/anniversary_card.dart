import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_format.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The two things to do for someone who passed. [onPlay] null: there is no
/// voice this member can hear, so there is no play button.
class RemembranceActions extends StatelessWidget {
  const RemembranceActions({
    required this.person,
    required this.onPlay,
    required this.onAddMemory,
    super.key,
  });

  final Person person;
  final VoidCallback? onPlay;
  final VoidCallback onAddMemory;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return Column(
      children: [
        if (onPlay != null) ...[
          AppButton.primary(
            key: const Key('remembrance_play'),
            wrap: true,
            label: s.remembrancePlay(genderKey(person), person.fullName),
            icon: AdaptiveIcons.play(context),
            onPressed: onPlay,
          ),
          SizedBox(height: AppDimens.sm),
        ],
        AppButton.secondary(
          key: const Key('remembrance_add_memory'),
          wrap: true,
          label: s.remembranceAddMemory,
          icon: AdaptiveIcons.record(context),
          onPressed: onAddMemory,
        ),
      ],
    );
  }
}

/// The card of the days around the date of passing (spec 09): quiet, a moon,
/// "Today, 5 years ago" and the two actions. [onShown] fires once it is on
/// screen.
class AnniversaryCard extends StatefulWidget {
  const AnniversaryCard({
    required this.person,
    required this.anniversary,
    required this.onPlay,
    required this.onAddMemory,
    this.onShown,
    super.key,
  });

  final Person person;
  final Anniversary anniversary;
  final VoidCallback? onPlay;
  final VoidCallback onAddMemory;
  final VoidCallback? onShown;

  @override
  State<AnniversaryCard> createState() => _AnniversaryCardState();
}

class _AnniversaryCardState extends State<AnniversaryCard> {
  @override
  void initState() {
    super.initState();
    widget.onShown?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final person = widget.person;
    final years = widget.anniversary.years;
    final digits = localizedDigits('$years', Localizations.localeOf(context));
    final title = widget.anniversary.isToday
        ? s.remembranceToday(years, digits)
        : s.remembranceThisWeek(years, digits);
    final gender = genderKey(person);
    final body = widget.onPlay == null
        ? s.remembranceNoVoice(gender, person.fullName)
        : widget.anniversary.isToday
        ? s.remembranceListeningToday(gender, person.fullName)
        : s.remembranceListeningWeek(gender, person.fullName);
    return AppCard(
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    AdaptiveIcons.moon(context),
                    size: AppDimens.iconMd,
                    color: scheme.primary,
                  ),
                ),
                SizedBox(width: AppDimens.sm),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.label.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: AppDimens.sm),
            Text(
              body,
              style: AppTextStyles.body.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppDimens.lg),
            RemembranceActions(
              person: person,
              onPlay: widget.onPlay,
              onAddMemory: widget.onAddMemory,
            ),
          ],
        ),
      ),
    );
  }
}
