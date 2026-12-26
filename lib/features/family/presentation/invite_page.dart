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

/// Invite family: a QR code for the table, WhatsApp, the share sheet and a
/// short code to copy. The owner can change the code.
class InvitePage extends ConsumerStatefulWidget {
  const InvitePage({
    required this.familyName,
    required this.shortCode,
    required this.isOwner,
    required this.onRotate,
    this.webHost,
    this.from = 'unknown',
    this.joinLinks = false,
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

  /// Flag `join_links`: the link card layout and messages of spec 16.
  final bool joinLinks;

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
    if (!widget.joinLinks) {
      unawaited(Analytics.capture('invite_shared', {'via': 'qr_shown'}));
    }
  }

  /// The link in the QR code and the messages. A verified web link wins
  /// once configured; the app scheme works now.
  String get link => InviteLinks.link(_code, host: widget.webHost);

  /// The https link, when a verified host is configured.
  String? get _webLink => InviteLinks.webLink(_code, host: widget.webHost);

  String _message(BuildContext context) {
    final l10n = context.l10n;
    if (!widget.joinLinks) return l10n.inviteMessage(link, _code.display);
    final web = _webLink;
    // Without a website the app's own link can't be tapped in a chat, so
    // the message carries the code and says what to do with it.
    return web == null
        ? l10n.inviteMessageCode(_code.display)
        : l10n.inviteMessageLink(web);
  }

  void _shared(String via) {
    if (widget.joinLinks) {
      unawaited(Analytics.capture('invite_link_shared', {'via': via}));
    }
  }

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

  /// Spec 16: the link (or code) card, WhatsApp, copy, QR, the small code.
  List<Widget> _sheet(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final actions = ref.read(inviteActionsProvider);
    final say = appMessenger(context);
    final web = _webLink;
    return [
      Text(
        l10n.inviteSendHint(widget.familyName),
        style: AppTextStyles.body.copyWith(color: scheme.onSurface),
      ),
      SizedBox(height: AppDimens.lg),
      AppCard(
        child: Padding(
          padding: EdgeInsets.all(AppDimens.lg),
          child: Semantics(
            label: web == null ? l10n.inviteCodeLabel : l10n.inviteLinkLabel,
            child: Text(
              web == null ? _code.display : web.substring('https://'.length),
              key: const Key('invite_card'),
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: AppTextStyles.title.copyWith(
                color: scheme.onSurface,
                letterSpacing: web == null ? 2 : null,
              ),
            ),
          ),
        ),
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
      AppButton.secondary(
        key: const Key('invite_copy_link'),
        wrap: true,
        label: web == null ? l10n.inviteCopyInvite : l10n.inviteCopyLink,
        onPressed: () {
          unawaited(actions.copy(web ?? _message(context)));
          _shared('copy');
          say(web == null ? l10n.inviteInviteCopied : l10n.inviteLinkCopied);
        },
      ),
      SizedBox(height: AppDimens.sm),
      AppButton.secondary(
        key: const Key('invite_show_qr'),
        wrap: true,
        label: _showQr ? l10n.inviteHideQr : l10n.inviteShowQr,
        onPressed: () {
          if (!_showQr) _shared('qr');
          setState(() => _showQr = !_showQr);
        },
      ),
      if (_showQr) ...[SizedBox(height: AppDimens.lg), _qr(context)],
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
      if (web != null)
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppDimens.sm,
          children: [
            Text(
              '${l10n.inviteCodeLabel}: \u2066${_code.display}\u2069',
              style: AppTextStyles.caption.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            AppButton.text(
              key: const Key('invite_copy_code'),
              label: l10n.inviteCopy,
              onPressed: () {
                unawaited(actions.copy(_code.value));
                _shared('copy');
                say(l10n.inviteCodeCopied);
              },
            ),
          ],
        ),
      SizedBox(height: AppDimens.lg),
      Text(
        l10n.inviteFooter,
        style: AppTextStyles.caption.copyWith(color: scheme.onSurfaceVariant),
        textAlign: TextAlign.center,
      ),
    ];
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
    final say = appMessenger(context);
    return AppScaffold(
      title: l10n.inviteTitle,
      actions: [
        if (widget.isOwner)
          AppMenuButton<int>(
            tooltip: l10n.inviteMore,
            onSelected: (_) => unawaited(_rotate()),
            items: [AppMenuItem(value: 0, label: l10n.inviteChangeCode)],
          ),
      ],
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(AppDimens.lg),
          children: widget.joinLinks
              ? _sheet(context)
              : [
                  Text(
                    l10n.inviteScanHint(widget.familyName),
                    style: AppTextStyles.body.copyWith(color: scheme.onSurface),
                  ),
                  SizedBox(height: AppDimens.lg),
                  _qr(context),
                  SizedBox(height: AppDimens.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Semantics(
                        label: l10n.inviteCodeLabel,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            _code.display,
                            style: AppTextStyles.title.copyWith(
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: AppDimens.md),
                      AppButton.text(
                        onPressed: () {
                          unawaited(actions.copy(_code.value));
                          unawaited(
                            Analytics.capture('invite_shared', {'via': 'copy'}),
                          );
                          say(l10n.inviteCodeCopied);
                        },
                        label: l10n.inviteCopy,
                      ),
                    ],
                  ),
                  SizedBox(height: AppDimens.lg),
                  AppButton.primary(
                    onPressed: () {
                      unawaited(actions.openWhatsApp(_message(context)));
                      unawaited(
                        Analytics.capture('invite_shared', {'via': 'whatsapp'}),
                      );
                    },
                    label: l10n.inviteSendWhatsApp,
                  ),
                  SizedBox(height: AppDimens.sm),
                  AppButton.secondary(
                    onPressed: () {
                      unawaited(actions.share(_message(context)));
                      unawaited(
                        Analytics.capture('invite_shared', {'via': 'share'}),
                      );
                    },
                    label: l10n.inviteShareOther,
                  ),
                  SizedBox(height: AppDimens.lg),
                  Text(
                    l10n.inviteFooter,
                    style: AppTextStyles.caption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
        ),
      ),
    );
  }
}
