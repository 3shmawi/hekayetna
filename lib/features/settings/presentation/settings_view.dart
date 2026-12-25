import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/settings/presentation/widgets/settings_module_sections.dart';
import 'package:family_stories/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Language, theme and About. Pure UI: state comes in, changes go out
/// through callbacks, so it works with any state-management choice.
///
/// Groups of compact rows on cards, each group's name above it (the iOS
/// settings layout): a row shows its current value at the end and opens a
/// sheet to pick; closing the sheet changes nothing.
class SettingsView extends StatelessWidget {
  const SettingsView({
    required this.settings,
    required this.onLocaleChanged,
    required this.onThemeModeChanged,
    this.onOpenStorage,
    this.onElderMode,
    this.onReminders,
    this.onExport,
    this.words,
    this.onWordsChanged,
    this.onDeleteWords,
    this.onOpenPrivacy,
    this.onOpenTerms,
    this.onOpenLicenses,
    super.key,
  });

  final AppSettings settings;
  final ValueChanged<Locale?> onLocaleChanged;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  /// Settings › Storage (spec 14); hidden while null.
  final VoidCallback? onOpenStorage;

  /// Elder mode setup (spec 08); hidden while null (flag off).
  final VoidCallback? onElderMode;

  /// Settings › Reminders (spec 15); hidden while null (flag off).
  final VoidCallback? onReminders;

  /// Download our stories (spec 18); hidden while null (flag off).
  final VoidCallback? onExport;

  /// The family's settings for the words of stories (spec 10). Shown to the
  /// family owner only, and only once a transcription service exists (or
  /// there is still something to turn off or delete).
  final TranscriptionSettings? words;
  final ValueChanged<bool>? onWordsChanged;
  final VoidCallback? onDeleteWords;

  /// The privacy policy and terms on the website; each row is hidden while
  /// its callback is null.
  final VoidCallback? onOpenPrivacy;
  final VoidCallback? onOpenTerms;

  /// Flutter's licenses page (fonts, packages); hidden while null.
  final VoidCallback? onOpenLicenses;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final languages = <(String, Locale?)>[
      (l10n.settingsLanguageSystem, null),
      (l10n.languageEnglish, const Locale('en')),
      (l10n.languageArabic, const Locale('ar')),
    ];
    final languageIndex = switch (settings.locale?.languageCode) {
      'en' => 1,
      'ar' => 2,
      _ => 0,
    };
    String themeLabel(ThemeMode mode) => switch (mode) {
      ThemeMode.system => l10n.settingsThemeSystem,
      ThemeMode.light => l10n.settingsThemeLight,
      ThemeMode.dark => l10n.settingsThemeDark,
    };
    return AppScaffold(
      title: l10n.settingsTitle,
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          0,
          AppDimens.lg,
          AppDimens.xxl,
        ),
        children: [
          SettingsSectionHeader(l10n.settingsAppearance),
          SettingsGroup(
            children: [
              SettingsRow(
                key: const Key('settings_language'),
                label: l10n.settingsLanguage,
                icon: AdaptiveIcons.language(context),
                value: languages[languageIndex].$1,
                onTap: () async {
                  final picked = await showSettingsChoice(
                    context,
                    title: l10n.settingsLanguage,
                    choices: [for (final l in languages) l.$1],
                    selected: languageIndex,
                  );
                  if (picked != null) onLocaleChanged(languages[picked].$2);
                },
              ),
              SettingsRow(
                key: const Key('settings_theme'),
                label: l10n.settingsTheme,
                icon: AdaptiveIcons.theme(context),
                value: themeLabel(settings.themeMode),
                onTap: () async {
                  final picked = await showSettingsChoice(
                    context,
                    title: l10n.settingsTheme,
                    choices: [for (final m in ThemeMode.values) themeLabel(m)],
                    selected: settings.themeMode.index,
                  );
                  if (picked != null) {
                    onThemeModeChanged(ThemeMode.values[picked]);
                  }
                },
              ),
            ],
          ),
          if (onOpenStorage != null) ...[
            SettingsSectionHeader(l10n.storageTitle),
            SettingsGroup(
              children: [
                SettingsRow(
                  key: const Key('settings_storage'),
                  label: l10n.storageTitle,
                  icon: AdaptiveIcons.storage(context),
                  onTap: onOpenStorage,
                ),
              ],
            ),
          ],
          if (onExport != null) ...[
            SettingsSectionHeader(l10n.exportSection),
            SettingsGroup(
              children: [
                SettingsRow(
                  key: const Key('settings_export'),
                  label: l10n.exportTitle,
                  icon: AdaptiveIcons.archive(context),
                  onTap: onExport,
                ),
              ],
            ),
          ],
          if (words case final words?
              when words.isOwner &&
                  (words.available || words.enabled || words.hasWords)) ...[
            SettingsSectionHeader(l10n.transcriptTitle),
            SettingsGroup(
              children: [
                if (words.available || words.enabled)
                  SettingsSwitchRow(
                    key: const Key('settings_words'),
                    label: l10n.transcriptSettingsSwitch,
                    subtitle: words.available
                        ? l10n.transcriptSettingsSubtitle(words.providerName)
                        : l10n.transcriptSettingsOff,
                    icon: AdaptiveIcons.privacy(context),
                    value: words.enabled,
                    onChanged: (on) => onWordsChanged?.call(on),
                  ),
                if (words.hasWords)
                  SettingsRow(
                    key: const Key('settings_words_delete'),
                    label: l10n.transcriptDeleteAll,
                    icon: AdaptiveIcons.archive(context),
                    onTap: onDeleteWords,
                  ),
              ],
            ),
          ],
          if (onReminders != null) ...[
            SettingsSectionHeader(l10n.remindersTitle),
            SettingsGroup(
              children: [
                SettingsRow(
                  key: const Key('settings_reminders'),
                  label: l10n.remindersTitle,
                  icon: AdaptiveIcons.reminders(context),
                  onTap: onReminders,
                ),
              ],
            ),
          ],
          if (onElderMode != null) ...[
            SettingsSectionHeader(l10n.settingsElderTitle),
            SettingsGroup(
              children: [
                SettingsLinkRow(
                  key: const Key('settings_elder'),
                  label: l10n.settingsElderTitle,
                  hint: l10n.settingsElderHint,
                  icon: AdaptiveIcons.profile(context),
                  onTap: onElderMode!,
                ),
              ],
            ),
          ],
          const SettingsModuleSections(),
          SettingsSectionHeader(l10n.settingsAbout),
          SettingsGroup(
            children: [
              const SettingsVersionTile(),
              if (onOpenPrivacy != null)
                SettingsRow(
                  key: const Key('settings_privacy'),
                  label: l10n.settingsPrivacy,
                  icon: AdaptiveIcons.privacy(context),
                  onTap: onOpenPrivacy,
                ),
              if (onOpenTerms != null)
                SettingsRow(
                  key: const Key('settings_terms'),
                  label: l10n.settingsTerms,
                  icon: AdaptiveIcons.terms(context),
                  onTap: onOpenTerms,
                ),
              if (onOpenLicenses != null)
                SettingsRow(
                  key: const Key('settings_licenses'),
                  label: l10n.settingsLicenses,
                  icon: AdaptiveIcons.licenses(context),
                  onTap: onOpenLicenses,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
