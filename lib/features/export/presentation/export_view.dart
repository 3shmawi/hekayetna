import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/export/data/story_exporter.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:family_stories/features/settings/presentation/storage_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show AsyncData, AsyncError, AsyncValue;

/// "Use mobile data?" with the estimated size. True: go on.
Future<bool> confirmMobileData(BuildContext context, int bytes) async {
  final size = formatStorage(context, bytes);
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
            Text(l10n.exportMobileTitle, style: AppTextStyles.headline),
            SizedBox(height: AppDimens.sm),
            Text(l10n.exportMobileBody(size), style: AppTextStyles.body),
            SizedBox(height: AppDimens.lg),
            AppButton.primary(
              key: const Key('export_mobile_confirm'),
              label: l10n.exportMobileConfirm,
              wrap: true,
              onPressed: () => Navigator.of(sheet).pop(true),
            ),
            SizedBox(height: AppDimens.sm),
            AppButton.secondary(
              key: const Key('export_mobile_cancel'),
              label: l10n.cancel,
              wrap: true,
              onPressed: () => Navigator.of(sheet).pop(false),
            ),
          ],
        ),
      );
    },
  );
  return yes ?? false;
}

/// What goes in the file, how far it is, and what became of it.
class ExportView extends StatelessWidget {
  const ExportView({
    required this.plan,
    required this.state,
    required this.onStart,
    required this.onCancel,
    required this.onShare,
    required this.onNew,
    this.onRetry,
    this.offline = false,
    super.key,
  });

  final AsyncValue<ExportPlan> plan;
  final ExportState state;
  final bool offline;

  /// Start, and Try again.
  final VoidCallback onStart;
  final VoidCallback onCancel;
  final VoidCallback onShare;
  final VoidCallback onNew;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.exportTitle,
      body: switch (state) {
        ExportRunning() => _page(
          context,
          _running(context, state as ExportRunning),
        ),
        ExportReady() => _page(context, _ready(context, state as ExportReady)),
        ExportStopped() => _page(
          context,
          _stopped(context, state as ExportStopped),
        ),
        ExportIdle() => switch (plan) {
          AsyncData(:final value) when value.stories.isEmpty => EmptyView(
            message: l10n.exportEmpty,
          ),
          AsyncData(:final value) => _page(context, _idle(context, value)),
          AsyncError(:final error) => ErrorView(
            failure: AppFailure.from(error),
            onRetry: onRetry,
          ),
          _ => const LoadingView(),
        },
      },
    );
  }

  Widget _page(BuildContext context, List<Widget> children) => ListView(
    padding: EdgeInsetsDirectional.fromSTEB(
      AppDimens.lg,
      AppDimens.lg,
      AppDimens.lg,
      AppDimens.xxl,
    ),
    children: children,
  );

  Widget _text(
    BuildContext context,
    String text, {
    TextStyle? style,
    Color? color,
    Key? key,
  }) => Padding(
    padding: EdgeInsetsDirectional.only(bottom: AppDimens.md),
    child: Text(
      text,
      key: key,
      style: (style ?? AppTextStyles.body).copyWith(
        color: color ?? Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );

  String _number(BuildContext context, int n) =>
      localizedDigits('$n', Localizations.localeOf(context));

  List<Widget> _idle(BuildContext context, ExportPlan value) {
    final l10n = context.l10n;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return [
      _text(context, l10n.exportIntro),
      _text(
        context,
        localizedDigits(
          l10n.exportIncludes(
            value.stories.length,
            formatStorage(context, value.totalBytes),
          ),
          Localizations.localeOf(context),
        ),
        key: const Key('export_includes'),
        style: AppTextStyles.title,
      ),
      _text(context, l10n.exportPrivacy, color: muted),
      if (offline && value.missingBytes > 0)
        _text(
          context,
          l10n.exportOfflineNote,
          key: const Key('export_offline_note'),
          color: muted,
        ),
      SizedBox(height: AppDimens.md),
      AppButton.primary(
        key: const Key('export_start'),
        label: l10n.exportStart,
        wrap: true,
        onPressed: onStart,
      ),
    ];
  }

  List<Widget> _running(BuildContext context, ExportRunning running) {
    final l10n = context.l10n;
    final label = running.packing ? l10n.exportPacking : l10n.exportGetting;
    final count = l10n.exportProgress(
      _number(context, running.done),
      _number(context, running.total),
    );
    return [
      _text(context, label, style: AppTextStyles.title),
      Semantics(
        label: label,
        value: count,
        child: LinearProgressIndicator(
          value: running.total == 0 ? 0 : running.done / running.total,
          minHeight: AppDimens.sm,
          backgroundColor: context.hk.line,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        ),
      ),
      SizedBox(height: AppDimens.sm),
      if (running.total > 0)
        _text(context, count, key: const Key('export_progress')),
      _text(
        context,
        l10n.exportKeepOpen,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      SizedBox(height: AppDimens.md),
      AppButton.secondary(
        key: const Key('export_cancel'),
        label: l10n.cancel,
        wrap: true,
        onPressed: onCancel,
      ),
    ];
  }

  List<Widget> _ready(BuildContext context, ExportReady ready) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return [
      _text(context, l10n.exportDoneTitle, style: AppTextStyles.headline),
      if (ready.missing > 0)
        _text(
          context,
          localizedDigits(
            l10n.exportMissing(ready.missing),
            Localizations.localeOf(context),
          ),
          key: const Key('export_missing'),
          color: scheme.error,
        ),
      _text(context, l10n.exportPrivacy, color: scheme.onSurfaceVariant),
      SizedBox(height: AppDimens.md),
      AppButton.primary(
        key: const Key('export_share'),
        label: ready.shared ? l10n.exportShareAgain : l10n.exportShare,
        wrap: true,
        onPressed: onShare,
      ),
      if (ready.missing > 0) ...[
        SizedBox(height: AppDimens.sm),
        AppButton.secondary(
          key: const Key('export_try_again'),
          label: l10n.exportTryAgain,
          wrap: true,
          onPressed: onStart,
        ),
      ],
      SizedBox(height: AppDimens.sm),
      AppButton.text(
        key: const Key('export_new'),
        label: l10n.exportNew,
        wrap: true,
        onPressed: onNew,
      ),
    ];
  }

  List<Widget> _stopped(BuildContext context, ExportStopped stopped) {
    final l10n = context.l10n;
    final message = switch (stopped.reason) {
      ExportFailure.noSpace when stopped.neededBytes > 0 => l10n.exportNoSpace(
        formatStorage(context, stopped.neededBytes),
      ),
      ExportFailure.noSpace => l10n.exportNoSpaceWriting,
      ExportFailure.offline || ExportFailure.fetch => l10n.exportOffline,
      ExportFailure.other => l10n.exportFailed,
    };
    return [
      _text(
        context,
        message,
        key: const Key('export_error'),
        color: Theme.of(context).colorScheme.error,
      ),
      SizedBox(height: AppDimens.md),
      AppButton.primary(
        key: const Key('export_try_again'),
        label: l10n.exportTryAgain,
        wrap: true,
        onPressed: onStart,
      ),
    ];
  }
}
