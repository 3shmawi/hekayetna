import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/notifications/reminder_planner.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The master switch, one switch per kind, the time and names. Pure UI.
class RemindersView extends StatelessWidget {
  const RemindersView({
    required this.settings,
    required this.allowed,
    required this.onMaster,
    required this.onKind,
    required this.onTime,
    required this.onNames,
    required this.onAllow,
    this.onPush,
    super.key,
  });

  final AppSettings settings;

  /// False shows how to turn notifications on.
  final bool? allowed;
  final ValueChanged<bool> onMaster;
  final void Function(MemoryKind kind, {required bool on}) onKind;
  final ValueChanged<int> onTime;
  final ValueChanged<bool> onNames;
  final VoidCallback onAllow;

  /// "New stories shared with me" (spec 17); null while push isn't there.
  final ValueChanged<bool>? onPush;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    String time(int minutes) => MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60));
    String kindLabel(MemoryKind kind) => switch (kind) {
      MemoryKind.anniversary => l10n.remindersKindAnniversary,
      MemoryKind.birthday => l10n.remindersKindBirthday,
      MemoryKind.onThisDay => l10n.remindersKindOnThisDay,
      MemoryKind.toldAboutThisTime => l10n.remindersKindTold,
      MemoryKind.notHeard => l10n.remindersKindNotHeard,
      MemoryKind.question => l10n.remindersKindQuestion,
    };
    return AppScaffold(
      title: l10n.remindersTitle,
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          AppDimens.sm,
          AppDimens.lg,
          AppDimens.xxl,
        ),
        children: [
          if (allowed == false) ...[
            SettingsGroup(
              children: [
                Padding(
                  padding: EdgeInsets.all(AppDimens.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppDimens.sm,
                    children: [
                      Text(
                        l10n.remindersOffTitle,
                        style: AppTextStyles.label.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        l10n.remindersOffBody,
                        style: AppTextStyles.body.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      AdaptiveButton(
                        key: const Key('reminders_allow'),
                        onPressed: onAllow,
                        child: Text(l10n.remindersAllow),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: AppDimens.lg),
          ],
          if (onPush case final onPush?) ...[
            SettingsGroup(
              children: [
                _Inset(
                  SettingsSwitchRow(
                    key: const Key('push_stories'),
                    label: l10n.pushStories,
                    subtitle: l10n.pushStoriesHelp,
                    value: settings.pushStories,
                    onChanged: onPush,
                  ),
                ),
                // Also in the block below, which is hidden without
                // reminders.
                if (!settings.remindersOn)
                  _Inset(
                    SettingsSwitchRow(
                      key: const Key('reminders_names'),
                      label: l10n.remindersNames,
                      subtitle: l10n.remindersNamesHelp,
                      value: settings.reminderNames,
                      onChanged: onNames,
                    ),
                  ),
              ],
            ),
            SizedBox(height: AppDimens.lg),
          ],
          SettingsGroup(
            children: [
              _Inset(
                SettingsSwitchRow(
                  key: const Key('reminders_master'),
                  label: l10n.remindersMaster,
                  subtitle: l10n.remindersMasterHelp,
                  value: settings.remindersOn,
                  onChanged: onMaster,
                ),
              ),
            ],
          ),
          if (settings.remindersOn) ...[
            SettingsSectionHeader(l10n.remindersKinds),
            SettingsGroup(
              children: [
                for (final kind in MemoryKind.values)
                  _Inset(
                    SettingsSwitchRow(
                      key: Key('reminders_kind_${kind.slug}'),
                      label: kindLabel(kind),
                      value: !settings.reminderKindsOff.contains(kind.slug),
                      onChanged: (on) => onKind(kind, on: on),
                    ),
                  ),
              ],
            ),
            SettingsSectionHeader(l10n.remindersTime),
            SettingsGroup(
              children: [
                SettingsRow(
                  key: const Key('reminders_time'),
                  label: l10n.remindersTime,
                  value: time(settings.reminderMinutes),
                  onTap: () async {
                    final picked = await showSettingsChoice(
                      context,
                      title: l10n.remindersTime,
                      choices: [for (final m in kReminderTimeChoices) time(m)],
                      selected: kReminderTimeChoices.indexOf(
                        settings.reminderMinutes,
                      ),
                    );
                    if (picked != null) onTime(kReminderTimeChoices[picked]);
                  },
                ),
                _Inset(
                  SettingsSwitchRow(
                    key: const Key('reminders_names'),
                    label: l10n.remindersNames,
                    subtitle: l10n.remindersNamesHelp,
                    value: settings.reminderNames,
                    onChanged: onNames,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Keeps a switch row off the card's edges.
class _Inset extends StatelessWidget {
  const _Inset(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg),
    child: child,
  );
}
