import 'dart:math' as math;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// A group's name above its card: small, bold, muted (the iOS settings
/// layout).
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        AppDimens.xl,
        AppDimens.lg,
        AppDimens.sm,
      ),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: AppTextStyles.label.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// A card of [SettingsRow]s with hairlines between them.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppGroupCard(children: children);
}

/// One settings row, at least a touch target high: an icon, the label at
/// the start, the current value at the end, and a chevron when it opens
/// something. Drawn as an [AppListRow].
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.label,
    this.icon,
    this.value,
    this.valueKey,
    this.valueDirection,
    this.onTap,
    this.wrap = false,
    super.key,
  });

  /// The label wraps instead of being cut, and with large text the value
  /// moves under it.
  final bool wrap;

  final String label;
  final IconData? icon;
  final String? value;

  /// For tests that read the value.
  final Key? valueKey;

  /// LTR for numbers like `1.2.3 (45)`, which would read reversed in Arabic.
  final TextDirection? valueDirection;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stacked = wrap && MediaQuery.textScalerOf(context).scale(10) > 13;
    final trailingValue = stacked ? null : value;
    final row = AppListRow(
      wrap: wrap,
      subtitle: stacked ? value : null,
      leading: icon == null
          ? const SizedBox.shrink()
          : Icon(icon, size: AppDimens.iconMd, color: scheme.primary),
      title: label,
      trailing: trailingValue == null && onTap == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppDimens.sm,
              children: [
                // Next to the chevron at the end edge; a long value wraps.
                if (trailingValue case final value?)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: AppDimens.settingsValue,
                    ),
                    child: Text(
                      value,
                      key: valueKey,
                      textDirection: valueDirection,
                      textAlign: TextAlign.end,
                      style: AppTextStyles.body.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                // Mirrors in RTL: points to the end edge in both languages.
                if (onTap != null)
                  Icon(
                    AdaptiveIcons.forward(context),
                    size: AppDimens.iconMd,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
    );
    if (onTap == null) return MergeSemantics(child: row);
    return MergeSemantics(
      child: AppPressable(onTap: onTap, child: row),
    );
  }
}

/// A row that opens something, with a sentence under its label.
class SettingsLinkRow extends StatelessWidget {
  const SettingsLinkRow({
    required this.label,
    required this.hint,
    required this.icon,
    required this.onTap,
    super.key,
  });

  final String label;
  final String hint;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: AppPressable(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.buttonHeight),
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: AppDimens.lg,
              vertical: AppDimens.sm,
            ),
            child: Row(
              spacing: AppDimens.md,
              children: [
                Icon(icon, size: AppDimens.iconMd, color: scheme.primary),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: AppTextStyles.label.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        hint,
                        style: AppTextStyles.caption.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  AdaptiveIcons.forward(context),
                  size: AppDimens.iconMd,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A settings row with an on/off switch at the end; tapping anywhere on the
/// row flips it.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.icon,
    this.subtitle,
    super.key,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData? icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(
              kMinInteractiveDimension,
              AppDimens.buttonHeight,
            ),
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(vertical: AppDimens.sm),
            child: Row(
              spacing: AppDimens.lg,
              children: [
                if (icon case final icon?)
                  Icon(icon, size: AppDimens.iconMd, color: scheme.primary),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: AppTextStyles.body.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle case final subtitle?)
                        Text(
                          subtitle,
                          style: AppTextStyles.body.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                Switch.adaptive(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of the choice sheet: the label, and a check mark when [selected].
/// Selection is shown by the check and weight, not by colour, so the label
/// keeps full contrast on any surface (glass included).
class SettingsChoiceRow extends StatelessWidget {
  const SettingsChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(
                kMinInteractiveDimension,
                AppDimens.buttonHeight,
              ),
            ),
            child: Padding(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: AppDimens.sm,
              ),
              child: Row(
                spacing: AppDimens.lg,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: AppTextStyles.body.copyWith(
                        color: scheme.onSurface,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(AdaptiveIcons.check(context), color: scheme.primary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens a sheet to pick one of [choices] (language, theme). Returns the
/// picked index, or null when it's closed without a pick.
Future<int?> showSettingsChoice(
  BuildContext context, {
  required String title,
  required List<String> choices,
  required int selected,
}) => showAppSheet<int>(
  context,
  builder: (sheet) => SingleChildScrollView(
    padding: EdgeInsetsDirectional.fromSTEB(
      AppDimens.lg,
      0,
      AppDimens.lg,
      AppDimens.xl,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppDimens.xs,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: AppDimens.sm,
            vertical: AppDimens.sm,
          ),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: AppTextStyles.title.copyWith(
                color: Theme.of(sheet).colorScheme.onSurface,
              ),
            ),
          ),
        ),
        for (final (i, label) in choices.indexed)
          SettingsChoiceRow(
            key: Key('settings_choice_$i'),
            label: label,
            selected: i == selected,
            onTap: () => Navigator.of(sheet).pop(i),
          ),
      ],
    ),
  ),
);

/// The installed app version and build number, e.g. `1.2.3 (45)`. Read from
/// the platform (pubspec `version: 1.2.3+45`), so it always matches what the
/// stores and the update gate see. Empty until it loads.
class SettingsVersionTile extends StatelessWidget {
  const SettingsVersionTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        final info = snapshot.data;
        return SettingsRow(
          label: l10n.settingsVersion,
          icon: AdaptiveIcons.info(context),
          valueKey: const Key('settings_version'),
          valueDirection: TextDirection.ltr,
          value: info == null
              ? null
              : l10n.settingsVersionValue(info.version, info.buildNumber),
        );
      },
    );
  }
}
