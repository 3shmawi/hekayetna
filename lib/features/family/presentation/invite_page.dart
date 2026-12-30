import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/theme/app_colors.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/invite_actions.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Invite family (spec 21): WhatsApp, copy, a QR code for the table, the
/// short code to copy and the share sheet. The owner can change the code.
class InvitePage extends ConsumerStatefulWidget {
  const InvitePage({
    required this.familyName,
    required this.shortCode,
    required this.isOwner,
    required this.onRotate,
    this.webHost,
    this.from = 'unknown',
    super.key,
  });

  final String familyName;
  final ShortInviteCode shortCode;
  final bool isOwner;

  /// Owner only. Returns the new short code, or null if it failed.
  final Future<ShortInviteCode?> Function() onRotate;

  /// The configured website host, if any. Empty until the domain is verified,
  /// then links use `https://<host>/j/<code>` ([InviteLinks]).
  final String? webHost;

  /// Where the page was opened from, for analytics.
  final String from;

  @override
  ConsumerState<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends ConsumerState<InvitePage> {
  late ShortInviteCode _code = widget.shortCode;
  var _showQr = false;

  @override
  void initState() {
    super.initState();
    unawaited(Analytics.capture('invite_opened', {'from': widget.from}));
  }

  /// The link in the QR code and the messages. A verified web link wins
  /// once configured; the app scheme works now.
  String get link => InviteLinks.link(_code, host: widget.webHost);

  /// The https link, when a verified host is configured.
  String? get _webLink => InviteLinks.webLink(_code, host: widget.webHost);

  String _message(BuildContext context) {
    final l10n = context.l10n;
    final web = _webLink;
    // Without a website the app's own link can't be tapped in a chat, so
    // the message carries the code and says what to do with it.
    return web == null
        ? l10n.inviteMessageCode(_code.display)
        : l10n.inviteMessageLink(web);
  }

  void _shared(String via) =>
      unawaited(Analytics.capture('invite_link_shared', {'via': via}));

  Widget _qr(BuildContext context) => Center(
    // A white tile with dark modules even in dark mode: scanners need the
    // contrast.
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
      ),
      child: QrImageView(
        data: link,
        size: 220,
        padding: EdgeInsets.all(AppDimens.lg),
        backgroundColor: Colors.white,
        semanticsLabel: context.l10n.inviteQrSemantics,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: AppColors.ink,
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: AppColors.ink,
        ),
      ),
    ),
  );

  Widget _copyAndQr(BuildContext context) {
    final l10n = context.l10n;
    final actions = ref.read(inviteActionsProvider);
    final say = appMessenger(context);
    final web = _webLink;
    final copyLabel = web == null ? l10n.inviteCopyInvite : l10n.inviteCopyLink;
    final copy = AppButton.secondary(
      key: const Key('invite_copy_link'),
      wrap: true,
      horizontalPadding: AppDimens.md,
      label: copyLabel,
      onPressed: () {
        unawaited(actions.copy(web ?? _message(context)));
        _shared('copy');
        say(web == null ? l10n.inviteInviteCopied : l10n.inviteLinkCopied);
      },
    );
    final qr = AppButton.secondary(
      key: const Key('invite_show_qr'),
      wrap: true,
      horizontalPadding: AppDimens.md,
      label: _showQr ? l10n.inviteHideQr : l10n.inviteShowQr,
      onPressed: () {
        if (!_showQr) _shared('qr');
        setState(() => _showQr = !_showQr);
      },
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Side by side only while both labels fit on one line. Both QR
        // labels are measured, so showing the code never moves the buttons.
        final scaler = MediaQuery.textScalerOf(context);
        final room =
            (constraints.maxWidth - AppDimens.sm) / 2 - AppDimens.md * 2 - 2;
        final style = DefaultTextStyle.of(
          context,
        ).style.merge(AppTextStyles.label);
        bool fits(String label) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width <= room;
        }

        final stack =
            scaler.scale(10) > 12 ||
            ![copyLabel, l10n.inviteShowQr, l10n.inviteHideQr].every(fits);
        return stack
            ? Column(
                children: [
                  copy,
                  SizedBox(height: AppDimens.sm),
                  qr,
                ],
              )
            : Row(
                children: [
                  Expanded(child: copy),
                  SizedBox(width: AppDimens.sm),
                  Expanded(child: qr),
                ],
              );
      },
    );
  }

  /// The code, large, with its own Copy.
  Widget _codeCard(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final say = appMessenger(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark
            ? scheme.onSurface.withValues(alpha: 0.06)
            : scheme.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          AppDimens.xs,
          AppDimens.xs,
          AppDimens.xs,
        ),
        child: Row(
          children: [
            Expanded(
              // Read out letter by letter, so none is guessed at.
              child: Semantics(
                label:
                    '${l10n.inviteCodeLabel}: '
                    '${_code.value.split('').join(' ')}',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    _code.display,
                    key: const Key('invite_code'),
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    style: AppTextStyles.inviteCode.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: AppDimens.sm),
            AppButton.text(
              key: const Key('invite_copy_code'),
              label: l10n.inviteCopy,
              onPressed: () {
                unawaited(ref.read(inviteActionsProvider).copy(_code.value));
                _shared('copy');
                say(l10n.inviteCodeCopied);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _rotate() async {
    final l10n = context.l10n;
    final say = appMessenger(context);
    final ok = await showAdaptiveDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog.adaptive(
        title: Text(l10n.inviteChangeConfirmTitle),
        content: Text(l10n.inviteChangeConfirmBody),
        actions: [
          AdaptiveDialogAction(
            onPressed: () => Navigator.of(dialog).pop(false),
            isDefault: true,
            child: Text(l10n.cancel),
          ),
          AdaptiveDialogAction(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.inviteChangeConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final next = await widget.onRotate();
    if (!mounted) return;
    if (next == null) {
      say(l10n.errorUnknown);
      return;
    }
    setState(() => _code = next);
    unawaited(Analytics.capture('invite_code_rotated'));
    say(l10n.inviteCodeChanged);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final actions = ref.read(inviteActionsProvider);
    final soft = scheme.onSurfaceVariant;
    return AppScaffold(
      brand: true,
      title: l10n.inviteTitle,
      actions: [
        if (widget.isOwner)
          AppMenuButton<int>(
            tooltip: l10n.inviteMore,
            onSelected: (_) => unawaited(_rotate()),
            items: [AppMenuItem(value: 0, label: l10n.inviteChangeCode)],
          ),
      ],
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          AppDimens.sm,
          AppDimens.lg,
          AppDimens.xxl,
        ),
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.inviteHeading,
              style: AppTextStyles.title.copyWith(color: scheme.onSurface),
            ),
          ),
          SizedBox(height: AppDimens.xs),
          Text(
            l10n.inviteJoinHint(widget.familyName),
            style: AppTextStyles.caption.copyWith(color: soft),
          ),
          SizedBox(height: AppDimens.lg),
          AppButton.primary(
            key: const Key('invite_whatsapp'),
            wrap: true,
            label: l10n.inviteSendWhatsApp,
            onPressed: () async {
              _shared('whatsapp');
              var opened = false;
              try {
                opened = await actions.openWhatsApp(_message(context));
              } on Exception {
                opened = false;
              }
              // No browser or WhatsApp: the share sheet still works.
              if (!opened && context.mounted) {
                await actions.share(_message(context));
              }
            },
          ),
          SizedBox(height: AppDimens.sm),
          _copyAndQr(context),
          if (_showQr) ...[SizedBox(height: AppDimens.lg), _qr(context)],
          SizedBox(height: AppDimens.xl),
          AppSectionLabel(l10n.inviteCodeLabel),
          SizedBox(height: AppDimens.sm),
          _codeCard(context),
          SizedBox(height: AppDimens.sm),
          AppButton.text(
            key: const Key('invite_share_other'),
            expand: true,
            wrap: true,
            label: l10n.inviteShareOther,
            onPressed: () {
              unawaited(actions.share(_message(context)));
              unawaited(Analytics.capture('invite_shared', {'via': 'share'}));
            },
          ),
          SizedBox(height: AppDimens.lg),
          Text(
            l10n.inviteFooter,
            style: AppTextStyles.caption.copyWith(color: soft),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
