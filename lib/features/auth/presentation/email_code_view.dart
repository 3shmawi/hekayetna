import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/auth/auth_redirect.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/ui/auth_chrome.dart';
import 'package:family_stories/features/auth/data/email_code.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// How long before another code can be asked for.
const emailCodeResendWait = Duration(seconds: 60);

/// Sign in with an emailed code (spec 16, flag `email_code`): the address,
/// then the code. Pure UI; the page does the work.
class EmailCodeView extends StatefulWidget {
  const EmailCodeView({
    required this.onSend,
    required this.onVerify,
    required this.onChangeEmail,
    required this.onUsePassword,
    this.sentTo,
    this.sendCount = 0,
    this.busy = false,
    this.error,
    this.onLocaleChanged,
    this.invite,
    this.inviteFirst = false,
    this.initialEmail = '',
    super.key,
  });

  /// Asks for a code, the first time and again.
  final ValueChanged<String> onSend;
  final ValueChanged<String> onVerify;
  final VoidCallback onChangeEmail;

  /// Takes the address typed so far.
  final ValueChanged<String> onUsePassword;

  /// The address the code went to; null on the first step.
  final String? sentTo;

  /// Grows with every code sent; restarts the countdown.
  final int sendCount;
  final bool busy;
  final String? error;
  final ValueChanged<Locale>? onLocaleChanged;

  /// "Paste your invite", above or below the form.
  final Widget? invite;
  final bool inviteFirst;
  final String initialEmail;

  @override
  State<EmailCodeView> createState() => _EmailCodeViewState();
}

class _EmailCodeViewState extends State<EmailCodeView> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  String? _emailError;

  /// The code already sent for checking, so it goes once.
  String? _submitted;
  Timer? _timer;
  var _wait = 0;

  @override
  void initState() {
    super.initState();
    if (widget.sentTo != null) _startCountdown();
  }

  @override
  void didUpdateWidget(EmailCodeView old) {
    super.didUpdateWidget(old);
    if (widget.sendCount != old.sendCount && widget.sentTo != null) {
      _code.clear();
      _submitted = null;
      _startCountdown();
    }
    if (widget.sentTo == null && old.sentTo != null) {
      _code.clear();
      _submitted = null;
      _timer?.cancel();
    }
  }

  void _startCountdown() {
    _timer?.cancel();
    _wait = emailCodeResendWait.inSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  void _send() {
    final ok = AuthInput.isEmail(_email.text);
    setState(() => _emailError = ok ? null : context.l10n.authEmailInvalid);
    if (ok && !widget.busy) widget.onSend(_email.text.trim());
  }

  void _onCode(String value) {
    if (value.length < AuthInput.emailCodeLength) {
      _submitted = null;
      return;
    }
    if (value != _submitted) _verify();
  }

  void _verify() {
    final code = _code.text;
    if (widget.busy || code.length != AuthInput.emailCodeLength) return;
    _submitted = code;
    widget.onVerify(code);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sentTo = widget.sentTo;
    final enabled = !widget.busy;
    final invite = widget.invite;
    return AuthTheme(
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          return AppScaffold(
            background: AuthPalette.of(context).background,
            body: ListView(
              padding: EdgeInsets.all(AppDimens.xl),
              children: [
                const AuthEmblem(),
                SizedBox(height: AppDimens.xl),
                if (widget.onLocaleChanged case final onLocale?) ...[
                  AuthLanguageSwitch(onChanged: onLocale),
                  SizedBox(height: AppDimens.lg),
                ],
                if (invite != null && widget.inviteFirst) ...[
                  invite,
                  SizedBox(height: AppDimens.lg),
                ],
                AuthHeading(
                  sentTo == null ? l10n.emailCodeTitle : l10n.emailCodeEnter,
                ),
                SizedBox(height: AppDimens.sm),
                Text(
                  sentTo == null
                      ? l10n.emailCodeBody
                      : l10n.emailCodeSent(
                          AuthInput.emailCodeLength,
                          // Left to right inside Arabic text.
                          '\u2066$sentTo\u2069',
                        ),
                  style: AppTextStyles.body.copyWith(color: scheme.onSurface),
                ),
                SizedBox(height: AppDimens.lg),
                if (sentTo == null)
                  AuthField(
                    fieldKey: const Key('email_code_email'),
                    label: l10n.authEmail,
                    icon: AdaptiveIcons.mail(context),
                    controller: _email,
                    enabled: enabled,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.done,
                    maxLength: AuthInput.emailMaxLength,
                    errorText: _emailError,
                    onSubmitted: (_) => _send(),
                  )
                else
                  AppTextField(
                    textDirection: TextDirection.ltr,
                    fieldKey: const Key('email_code_field'),
                    label: l10n.emailCodeField,
                    controller: _code,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      TextInputFormatter.withFunction((old, next) {
                        final digits = extractEmailCode(next.text);
                        if (digits == next.text) return next;
                        return TextEditingValue(
                          text: digits,
                          selection: TextSelection.collapsed(
                            offset: digits.length,
                          ),
                        );
                      }),
                    ],
                    onChanged: _onCode,
                    onSubmitted: (_) => _verify(),
                  ),
                if (widget.error case final error? when error.isNotEmpty) ...[
                  SizedBox(height: AppDimens.lg),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      key: const Key('sign_in_error'),
                      style: AppTextStyles.body.copyWith(color: scheme.error),
                    ),
                  ),
                ],
                SizedBox(height: AppDimens.xl),
                if (sentTo == null)
                  AppButton.primary(
                    key: const Key('email_code_send'),
                    wrap: true,
                    label: l10n.emailCodeSend,
                    busy: widget.busy,
                    onPressed: enabled ? _send : null,
                  )
                else ...[
                  AppButton.primary(
                    key: const Key('email_code_verify'),
                    wrap: true,
                    label: l10n.inviteContinue,
                    busy: widget.busy,
                    onPressed: enabled ? _verify : null,
                  ),
                  SizedBox(height: AppDimens.sm),
                  AppButton.text(
                    key: const Key('email_code_resend'),
                    expand: true,
                    wrap: true,
                    label: _wait > 0
                        ? l10n.emailCodeResendIn(_wait)
                        : l10n.emailCodeResend,
                    onPressed: enabled && _wait <= 0
                        ? () => widget.onSend(sentTo)
                        : null,
                  ),
                  AppButton.text(
                    key: const Key('email_code_change'),
                    expand: true,
                    wrap: true,
                    label: l10n.emailCodeChange,
                    onPressed: enabled ? widget.onChangeEmail : null,
                  ),
                ],
                AppButton.text(
                  key: const Key('email_code_password'),
                  expand: true,
                  wrap: true,
                  label: l10n.emailCodeUsePassword,
                  onPressed: enabled
                      ? () => widget.onUsePassword(_email.text.trim())
                      : null,
                ),
                if (invite != null && !widget.inviteFirst) ...[
                  SizedBox(height: AppDimens.lg),
                  invite,
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
