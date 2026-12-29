import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show AsyncData, AsyncError, AsyncValue;

/// "412 MB", "1.2 GB", in the screen's digits.
String formatStorage(BuildContext context, int bytes) {
  final l10n = context.l10n;
  final locale = Localizations.localeOf(context);
  const mb = 1000 * 1000;
  if (bytes < 1000 * mb) {
    final value = (bytes / mb).ceil();
    return l10n.sizeMb(localizedDigits('$value', locale));
  }
  final gb = bytes / (1000 * mb);
  final text = gb == gb.roundToDouble()
      ? gb.toStringAsFixed(0)
      : gb.toStringAsFixed(1);
  return l10n.sizeGb(localizedDigits(text, locale));
}

/// What is on the phone and how much of it may be.
class StorageView extends StatelessWidget {
  const StorageView({
    required this.shelf,
    required this.limit,
    required this.policy,
    required this.onLimitChanged,
    required this.onPolicyChanged,
    required this.onKeepEverything,
    required this.onRemoveDownloaded,
    this.onRetry,
    super.key,
  });

  final AsyncValue<AudioShelf> shelf;
  final StorageLimit limit;
  final DownloadPolicy policy;
  final ValueChanged<StorageLimit> onLimitChanged;
  final ValueChanged<DownloadPolicy> onPolicyChanged;
  final ValueChanged<bool> onKeepEverything;

  /// Called after the member confirms.
  final VoidCallback onRemoveDownloaded;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.storageTitle,
      body: switch (shelf) {
        AsyncData(:final value) => _content(context, value),
        AsyncError(:final error) => ErrorView(
          failure: AppFailure.from(error),
          onRetry: onRetry,
        ),
        _ => const LoadingView(skeleton: SkeletonKind.row),
      },
    );
  }

  Widget _content(BuildContext context, AudioShelf data) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    String policyLabel(DownloadPolicy p) => switch (p) {
      DownloadPolicy.wifi => l10n.downloadWifi,
      DownloadPolicy.wifiAndMobile => l10n.downloadWifiMobile,
      DownloadPolicy.never => l10n.downloadNever,
    };
    final note = AppTextStyles.caption.copyWith(color: scheme.onSurfaceVariant);
    return ListView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        AppDimens.lg,
        AppDimens.lg,
        AppDimens.xxl,
      ),
      children: [
        Padding(
          padding: EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg),
          child: Text(
            l10n.storageUsed(formatStorage(context, data.totalBytes)),
            key: const Key('storage_used'),
            style: AppTextStyles.title.copyWith(color: scheme.onSurface),
          ),
        ),
        if (data.protectedOver(limit.bytes)) ...[
          SizedBox(height: AppDimens.sm),
          Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg),
            child: Text(
              l10n.storageOverLimit,
              key: const Key('storage_over_limit'),
              style: AppTextStyles.body.copyWith(color: scheme.error),
            ),
          ),
        ],
        SizedBox(height: AppDimens.lg),
        SettingsGroup(
          children: [
            SettingsRow(
              key: const Key('storage_limit'),
              label: l10n.storageLimit,
              value: formatStorage(context, limit.bytes),
              onTap: () async {
                final picked = await showSettingsChoice(
                  context,
                  title: l10n.storageLimit,
                  choices: [
                    for (final l in StorageLimit.values)
                      formatStorage(context, l.bytes),
                  ],
                  selected: limit.index,
                );
                if (picked != null) {
                  onLimitChanged(StorageLimit.values[picked]);
                }
              },
            ),
            Padding(
              // The same insets as the rows around it.
              padding: EdgeInsetsDirectional.only(
                start: AppDimens.lg,
                end: AppDimens.sm,
              ),
              child: SettingsSwitchRow(
                key: const Key('storage_keep_all'),
                label: l10n.keepEverything,
                value: data.keepEverything,
                onChanged: onKeepEverything,
              ),
            ),
            SettingsRow(
              key: const Key('storage_download'),
              label: l10n.downloadAutomatically,
              value: policyLabel(policy),
              onTap: () async {
                final picked = await showSettingsChoice(
                  context,
                  title: l10n.downloadAutomatically,
                  choices: [
                    for (final p in DownloadPolicy.values) policyLabel(p),
                  ],
                  selected: policy.index,
                );
                if (picked != null) {
                  onPolicyChanged(DownloadPolicy.values[picked]);
                }
              },
            ),
          ],
        ),
        SizedBox(height: AppDimens.sm),
        Padding(
          padding: EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg),
          child: Text(l10n.downloadHint, style: note),
        ),
        SizedBox(height: AppDimens.xl),
        SettingsGroup(
          children: [
            SettingsRow(
              key: const Key('storage_remove'),
              label: l10n.removeDownloaded,
              icon: AdaptiveIcons.delete(context),
              onTap: () async {
                if (await _confirm(context)) onRemoveDownloaded();
              },
            ),
          ],
        ),
      ],
    );
  }

  Future<bool> _confirm(BuildContext context) async {
    final yes = await showAppSheet<bool>(
      context,
      builder: (sheet) {
        final l10n = sheet.l10n;
        return SingleChildScrollView(
          padding: EdgeInsets.all(AppDimens.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.removeDownloadedTitle, style: AppTextStyles.headline),
              SizedBox(height: AppDimens.sm),
              Text(l10n.removeDownloadedBody, style: AppTextStyles.body),
              SizedBox(height: AppDimens.lg),
              AppButton.destructive(
                key: const Key('storage_remove_confirm'),
                label: l10n.removeDownloadedConfirm,
                onPressed: () => Navigator.of(sheet).pop(true),
              ),
              SizedBox(height: AppDimens.sm),
              AppButton.secondary(
                label: l10n.cancel,
                onPressed: () => Navigator.of(sheet).pop(false),
              ),
            ],
          ),
        );
      },
    );
    return yes ?? false;
  }
}
