import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/legal/legal_links.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/safety/data/terms.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Null: ask unless in demo mode. Tests force it either way.
final termsRequiredProvider = Provider<bool?>((ref) => null);

/// True when the member has accepted the rules, asking first if needed.
/// False means they declined: cancel only what they were about to do.
Future<bool> ensureTermsAccepted(BuildContext context, WidgetRef ref) async {
  final required = ref.read(termsRequiredProvider);
  if (!(required ?? !ref.read(isDemoModeProvider))) return true;
  final userId = ref.read(currentUserIdProvider);
  if (userId == null) return true;
  final terms = ref.read(termsStoreProvider);
  if (await terms.isAccepted(userId)) return true;
  if (!context.mounted) return false;
  final agreed = await showAppSheet<bool>(
    context,
    handleInside: true,
    builder: (sheet) {
      final link = LegalLinks.terms;
      return TermsSheetView(
        onAgree: () => Navigator.of(sheet).pop(true),
        onNotNow: () => Navigator.of(sheet).pop(false),
        onReadFull: link == null ? null : () => unawaited(openLegalPage(link)),
      );
    },
  );
  if (agreed != true) return false;
  try {
    await terms.accept(userId);
  } on Object catch (error, stackTrace) {
    // They agreed; only remembering it failed.
    unawaited(Monitoring.captureException(error, stackTrace));
  }
  unawaited(Analytics.capture('terms_accepted', {'version': Terms.version}));
  return true;
}

/// "Before you share": five short rules and the two answers.
class TermsSheetView extends StatelessWidget {
  const TermsSheetView({
    required this.onAgree,
    required this.onNotNow,
    this.onReadFull,
    super.key,
  });

  final VoidCallback onAgree;
  final VoidCallback onNotNow;

  /// Null while the website has no address.
  final VoidCallback? onReadFull;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final body = AppTextStyles.body.copyWith(color: scheme.onSurface);
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.xl,
        0,
        AppDimens.xl,
        AppDimens.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              s.termsSheetTitle,
              style: AppTextStyles.title.copyWith(color: scheme.onSurface),
            ),
          ),
          SizedBox(height: AppDimens.sm),
          Text(s.termsSheetIntro, style: body),
          for (final rule in [
            s.termsRule1,
            s.termsRule2,
            s.termsRule3,
            s.termsRule4,
            s.termsRule5,
          ])
            Padding(
              padding: EdgeInsetsDirectional.only(top: AppDimens.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•', style: body),
                  SizedBox(width: AppDimens.sm),
                  Expanded(child: Text(rule, style: body)),
                ],
              ),
            ),
          if (onReadFull != null) ...[
            SizedBox(height: AppDimens.sm),
            AppButton.text(
              key: const Key('terms_read_full'),
              label: s.termsReadFull,
              wrap: true,
              onPressed: onReadFull,
            ),
          ],
          SizedBox(height: AppDimens.xl),
          AppButton.primary(
            key: const Key('terms_agree'),
            label: s.termsAgree,
            wrap: true,
            onPressed: onAgree,
          ),
          SizedBox(height: AppDimens.sm),
          AppButton.text(
            key: const Key('terms_not_now'),
            label: s.termsNotNow,
            wrap: true,
            expand: true,
            onPressed: onNotNow,
          ),
        ],
      ),
    );
  }
}

/// Sends an accepted answer the server doesn't have yet, at start-up and
/// after sign-in.
class TermsResend extends ConsumerStatefulWidget {
  const TermsResend({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<TermsResend> createState() => _TermsResendState();
}

class _TermsResendState extends ConsumerState<TermsResend> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(currentUserIdProvider, (_, userId) {
      if (userId == null || ref.read(isDemoModeProvider)) return;
      unawaited(ref.read(termsStoreProvider).sendPending(userId));
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
