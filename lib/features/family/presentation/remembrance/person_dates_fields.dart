import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// The exact dates and the mercy-line switch being edited.
class PersonDates {
  PersonDates({this.birth, this.death, this.showMercyLine = true});

  DateTime? birth;
  DateTime? death;
  bool showMercyLine;

  /// The date of passing is before the birthday.
  bool get outOfOrder =>
      birth != null && death != null && death!.isBefore(birth!);
}

/// "Birthday", "Date of passing" and, once someone has passed (exact date or
/// the approximate text), the switch for the Arabic line. Changes [dates] in
/// place.
class PersonDatesFields extends StatefulWidget {
  const PersonDatesFields({
    required this.dates,
    required this.approxDeath,
    required this.today,
    super.key,
  });

  final PersonDates dates;
  final TextEditingController approxDeath;

  /// The phone's date; nothing later can be picked.
  final DateTime today;

  @override
  State<PersonDatesFields> createState() => _PersonDatesFieldsState();
}

class _PersonDatesFieldsState extends State<PersonDatesFields> {
  Future<void> _pick(DateTime? current, ValueChanged<DateTime?> set) async {
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final picked = await showAdaptiveDayPicker(
      context,
      first: DateTime(1800),
      initial: local(current ?? widget.today),
      last: local(widget.today),
    );
    if (picked == null || !mounted) return;
    setState(() => set(dateOnly(picked)));
  }

  Widget _field({
    required String key,
    required String label,
    required DateTime? value,
    required ValueChanged<DateTime?> set,
  }) {
    final s = context.l10n;
    final locale = Localizations.localeOf(context);
    final day = value == null
        ? null
        : localizedDigits(
            DateFormat.yMMMd(locale.toString()).format(value),
            locale,
          );
    final text = day == null ? label : '$label: $day';
    return Row(
      children: [
        Expanded(
          child: AppButton.secondary(
            key: Key(key),
            wrap: true,
            label: text,
            icon: AdaptiveIcons.calendar(context),
            onPressed: () => _pick(value, set),
          ),
        ),
        if (value != null)
          AppIconButton(
            key: Key('${key}_clear'),
            icon: AdaptiveIcons.close(context),
            tooltip: '${s.personDateClear}: $label',
            onPressed: () => setState(() => set(null)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final dates = widget.dates;
    final caption = AppTextStyles.caption.copyWith(color: context.hk.inkSoft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          key: 'person_birthday',
          label: s.personBirthday,
          value: dates.birth,
          set: (d) => dates.birth = d,
        ),
        SizedBox(height: AppDimens.sm),
        _field(
          key: 'person_passing',
          label: s.personPassingDate,
          value: dates.death,
          set: (d) => dates.death = d,
        ),
        SizedBox(height: AppDimens.xs),
        Text(s.personDateHint, style: caption),
        if (dates.outOfOrder)
          Text(
            s.personDatesOrder,
            style: caption.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ListenableBuilder(
          listenable: widget.approxDeath,
          builder: (context, _) =>
              dates.death == null && widget.approxDeath.text.trim().isEmpty
              ? const SizedBox.shrink()
              : Material(
                  type: MaterialType.transparency,
                  child: SettingsSwitchRow(
                    key: const Key('person_mercy_switch'),
                    label: s.personMercySwitch,
                    value: dates.showMercyLine,
                    onChanged: (v) => setState(() => dates.showMercyLine = v),
                  ),
                ),
        ),
      ],
    );
  }
}
