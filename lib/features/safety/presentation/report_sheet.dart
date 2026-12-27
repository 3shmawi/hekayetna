import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Asks why, and sends the report to the app's team.
Future<void> showReportSheet(
  BuildContext context,
  WidgetRef ref, {
  required ReportTarget target,
  required String targetId,
}) async {
  final show = appMessenger(context);
  final sentText = context.l10n.reportSent;
  final sent = await showAppSheet<bool>(
    context,
    handleInside: true,
    builder: (_) => ReportSheet(target: target, targetId: targetId),
  );
  if (sent ?? false) show(sentText);
}

/// Wires [ReportSheetView] to the repository. A failure stays in the sheet.
class ReportSheet extends ConsumerStatefulWidget {
  const ReportSheet({required this.target, required this.targetId, super.key});

  final ReportTarget target;
  final String targetId;

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<ReportSheet> {
  final _note = TextEditingController();
  ReportReason? _reason;
  var _busy = false;
  AppFailure? _failure;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null || _busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final result = await ref
        .read(safetyRepositoryProvider)
        .reportContent(
          type: widget.target,
          targetId: widget.targetId,
          reason: reason,
          note: _note.text,
        );
    if (result is Success<void>) {
      unawaited(
        Analytics.capture('content_reported', {
          'target': widget.target.name,
          'reason': reason.wire,
        }),
      );
    }
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop(true);
      case Failed(:final failure):
        setState(() {
          _busy = false;
          _failure = failure;
        });
    }
  }

  @override
  Widget build(BuildContext context) => ReportSheetView(
    reason: _reason,
    note: _note,
    busy: _busy,
    error: _failure?.message(context.l10n),
    onReason: (r) => setState(() => _reason = r),
    onSend: () => unawaited(_send()),
  );
}

class ReportSheetView extends StatelessWidget {
  const ReportSheetView({
    required this.reason,
    required this.note,
    required this.busy,
    required this.onReason,
    required this.onSend,
    this.error,
    super.key,
  });

  final ReportReason? reason;
  final TextEditingController note;
  final bool busy;
  final String? error;
  final ValueChanged<ReportReason> onReason;
  final VoidCallback onSend;

  static String label(AppLocalizations s, ReportReason r) => switch (r) {
    ReportReason.harmful => s.reportReasonHarmful,
    ReportReason.privacy => s.reportReasonPrivacy,
    ReportReason.harassment => s.reportReasonHarassment,
    ReportReason.sexual => s.reportReasonSexual,
    ReportReason.childSafety => s.reportReasonChild,
    ReportReason.other => s.reportReasonOther,
  };

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              s.reportTitle,
              style: AppTextStyles.title.copyWith(color: scheme.onSurface),
            ),
          ),
          SizedBox(height: AppDimens.xs),
          Text(
            s.reportIntro,
            style: AppTextStyles.body.copyWith(color: scheme.onSurfaceVariant),
          ),
          SizedBox(height: AppDimens.lg),
          AppChoiceList<ReportReason>(
            value: reason,
            onChanged: onReason,
            options: [
              for (final r in ReportReason.values)
                AppOption(
                  value: r,
                  label: label(s, r),
                  key: Key('report_reason_${r.name}'),
                ),
            ],
          ),
          SizedBox(height: AppDimens.lg),
          AppTextField(
            label: s.reportNote,
            controller: note,
            maxLines: 3,
            maxLength: SafetyRepository.noteMax,
          ),
          if (error != null) ...[
            SizedBox(height: AppDimens.sm),
            Semantics(
              liveRegion: true,
              child: Text(
                error!,
                key: const Key('report_error'),
                style: AppTextStyles.body.copyWith(color: scheme.error),
              ),
            ),
          ],
          SizedBox(height: AppDimens.lg),
          AppButton.primary(
            key: const Key('report_send'),
            label: s.reportSend,
            busy: busy,
            onPressed: reason == null || busy ? null : onSend,
          ),
        ],
      ),
    );
  }
}
