import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/auth/data/email_code_flag.dart';
import 'package:family_stories/features/auth/presentation/email_code_view.dart';
import 'package:family_stories/features/auth/presentation/sign_in_invite.dart';
import 'package:family_stories/features/auth/presentation/sign_in_view.dart';
import 'package:family_stories/features/family/data/join_links_flag.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wires [SignInView] to [Auth.service]. After a successful sign-in the
/// router's redirect leaves this screen by itself (core/auth/auth_redirect.dart).
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({this.inviteOpen = false, super.key});

  /// Start with "paste your invite" open (flag `join_links`).
  final bool inviteOpen;

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  bool _busy = false;
  String? _error;
  String? _notice;

  /// Where the code went (flag `email_code`); null before it is sent.
  String? _codeSentTo;
  var _sendCount = 0;
  var _usePassword = false;
  var _email = '';

  Future<void> _sendCode(String email) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _auth.sendEmailCode(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (result) {
        case Success():
          _codeSentTo = email;
          _email = email;
          _sendCount++;
        case Failed(:final failure):
          _error = failure.message(context.l10n);
      }
    });
    if (result is Failed) {
      unawaited(Analytics.capture('auth_failed', {'method': 'email_code'}));
    }
  }

  Future<void> _verifyCode(String code) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _auth.verifyEmailCode(_codeSentTo!, code);
    unawaited(
      Analytics.capture(result is Success ? 'sign_in' : 'auth_failed', {
        'method': 'email_code',
      }),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result case Failed(:final failure)) {
        _error = failure.message(context.l10n);
      }
    });
  }

  AuthService get _auth => Auth.service;

  Future<void> _run(
    String method,
    Future<Result<Object?>> Function() action, {
    String? notice,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    final result = await action();
    if (!mounted) return;
    final l10n = context.l10n;
    setState(() {
      _busy = false;
      result.fold(
        onSuccess: (value) {
          _notice = value == SignUpOutcome.confirmEmail
              ? l10n.authConfirmEmailSent
              : notice;
          unawaited(Analytics.capture('auth_succeeded', {'method': method}));
          if ((ref.read(emailCodeEnabledProvider).value ?? false) &&
              (method == 'email' || method == 'email_sign_up')) {
            unawaited(Analytics.capture('sign_in', {'method': 'password'}));
          }
        },
        onFailure: (failure) {
          // A closed Apple / Google sheet isn't an error.
          if (failure case AuthFailure(reason: AuthFailureReason.cancelled)) {
            return;
          }
          _error = failure.message(l10n);
          unawaited(Analytics.capture('auth_failed', {'method': method}));
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final codes = ref.watch(emailCodeEnabledProvider).value ?? false;
    final invite = (ref.watch(joinLinksEnabledProvider).value ?? false)
        ? SignInInvite(open: widget.inviteOpen)
        : null;
    final onLocale = ref.read(settingsControllerProvider.notifier).setLocale;
    if (codes && !_usePassword) {
      return EmailCodeView(
        onLocaleChanged: onLocale,
        busy: _busy,
        error: _error,
        sentTo: _codeSentTo,
        sendCount: _sendCount,
        initialEmail: _email,
        invite: invite,
        inviteFirst: widget.inviteOpen,
        onSend: (email) => unawaited(_sendCode(email)),
        onVerify: (code) => unawaited(_verifyCode(code)),
        onChangeEmail: () => setState(() {
          _codeSentTo = null;
          _error = null;
        }),
        onUsePassword: (email) => setState(() {
          _usePassword = true;
          _email = email;
          _codeSentTo = null;
          _error = null;
        }),
      );
    }
    return SignInView(
      onLocaleChanged: onLocale,
      busy: _busy,
      initialEmail: _email,
      invite: invite,
      inviteFirst: widget.inviteOpen,
      onUseCode: codes
          ? () => setState(() {
              _usePassword = false;
              _error = null;
              _notice = null;
            })
          : null,
      error: _error,
      notice: _notice,
      onSubmit: (mode, email, password) => unawaited(
        mode == SignInMode.signUp
            ? _run(
                'email_sign_up',
                () => _auth.signUpWithEmail(email: email, password: password),
              )
            : _run(
                'email',
                () => _auth.signInWithEmail(email: email, password: password),
              ),
      ),
      onForgotPassword: (email) => unawaited(
        _run(
          'password_reset',
          () => _auth.sendPasswordReset(email),
          notice: context.l10n.authResetSent,
        ),
      ),
      onSendLink: (email) => unawaited(
        _run(
          'sign_in_link',
          () => _auth.sendSignInLink(email),
          notice: context.l10n.authLinkSent,
        ),
      ),
      onApple: _auth.canUseApple
          ? () => unawaited(_run('apple', _auth.signInWithApple))
          : null,
      onGoogle: _auth.canUseGoogle
          ? () => unawaited(_run('google', _auth.signInWithGoogle))
          : null,
    );
  }
}
