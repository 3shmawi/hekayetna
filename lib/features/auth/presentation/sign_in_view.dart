import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/auth/auth_redirect.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/ui/auth_chrome.dart';
import 'package:family_stories/features/auth/presentation/sign_in_page.dart'
    show SignInPage;
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

enum SignInMode { signIn, signUp }

/// Email + password form, with Apple / Google buttons when they're
/// offered. Pure UI: the form's text and field errors live here, every
/// action goes out through a callback; [SignInPage] does the work.
class SignInView extends StatefulWidget {
  const SignInView({
    required this.onSubmit,
    required this.onForgotPassword,
    required this.onSendLink,
    this.onApple,
    this.onGoogle,
    this.onLocaleChanged,
    this.onUseCode,
    this.invite,
    this.inviteFirst = false,
    this.initialEmail = '',
    this.busy = false,
    this.error,
    this.notice,
    super.key,
  });

  final void Function(SignInMode mode, String email, String password) onSubmit;
  final ValueChanged<String> onForgotPassword;

  /// Emails a sign-in link (no password): the accessible path for older
  /// family members. Shown in sign-in mode only.
  final ValueChanged<String> onSendLink;

  /// Each social button is hidden while its callback is null.
  final VoidCallback? onApple;
  final VoidCallback? onGoogle;

  /// Language switch shown above the form, before anyone is signed in.
  /// Hidden while null.
  final ValueChanged<Locale>? onLocaleChanged;

  /// Back to signing in with an emailed code (flag `email_code`); hidden
  /// while null.
  final VoidCallback? onUseCode;

  /// "Paste your invite" (flag `join_links`), above or below the form.
  final Widget? invite;
  final bool inviteFirst;
  final String initialEmail;

  /// An action is running: buttons are disabled and a spinner shows.
  final bool busy;

  /// A failure message, or an information (e.g. "check your email").
  final String? error;
  final String? notice;

  @override
  State<SignInView> createState() => _SignInViewState();
}

class _SignInViewState extends State<SignInView> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  final GlobalKey _emailAt = GlobalKey();
  final GlobalKey _passwordAt = GlobalKey();
  SignInMode _mode = SignInMode.signIn;
  String? _emailError;
  String? _passwordError;
  bool _showPassword = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool _validEmail() {
    final ok = AuthInput.isEmail(_email.text);
    setState(() => _emailError = ok ? null : context.l10n.authEmailInvalid);
    if (!ok) _reveal(_emailAt);
    return ok;
  }

  /// Brings a field with an error back on screen: with the keyboard up it
  /// is above the fold by the time the button is reached.
  void _reveal(GlobalKey field) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = field.currentContext;
      if (at == null || !at.mounted) return;
      Scrollable.ensureVisible(
        at,
        alignment: 0.1,
        duration: MediaQuery.disableAnimationsOf(at)
            ? Duration.zero
            : const Duration(milliseconds: 200),
      );
    });
  }

  void _submit() {
    final l10n = context.l10n;
    final emailOk = _validEmail();
    final passwordOk = AuthInput.isPassword(_password.text);
    setState(
      () => _passwordError = passwordOk
          ? null
          : l10n.authPasswordTooShort(AuthInput.passwordMinLength),
    );
    if (emailOk && !passwordOk) _reveal(_passwordAt);
    if (emailOk && passwordOk) {
      widget.onSubmit(_mode, _email.text.trim(), _password.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final signUp = _mode == SignInMode.signUp;
    final enabled = !widget.busy;
    return AuthTheme(
      child: Builder(
        builder: (context) => AppScaffold(
          background: AuthPalette.of(context).background,
          body: ListView(
            padding: EdgeInsets.all(AppDimens.xl),
            // One child, not a lazy list: a field scrolled away keeps its
            // focus and its error.
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthEmblem(),
                  SizedBox(height: AppDimens.xl),
                  if (widget.onLocaleChanged case final onLocale?) ...[
                    AuthLanguageSwitch(onChanged: onLocale),
                    SizedBox(height: AppDimens.lg),
                  ],
                  if (widget.invite case final invite?
                      when widget.inviteFirst) ...[
                    invite,
                    SizedBox(height: AppDimens.lg),
                  ],
                  if (signUp) ...[
                    AuthHeading(l10n.authSignUpTitle),
                    SizedBox(height: AppDimens.lg),
                  ],
                  AuthField(
                    key: _emailAt,
                    fieldKey: const Key('sign_in_email'),
                    label: l10n.authEmail,
                    icon: AdaptiveIcons.mail(context),
                    controller: _email,
                    enabled: enabled,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    maxLength: AuthInput.emailMaxLength,
                    errorText: _emailError,
                  ),
                  SizedBox(height: AppDimens.lg),
                  AuthField(
                    key: _passwordAt,
                    fieldKey: const Key('sign_in_password'),
                    label: l10n.authPassword,
                    icon: AdaptiveIcons.lock(context),
                    controller: _password,
                    enabled: enabled,
                    obscureText: !_showPassword,
                    autofillHints: [
                      if (signUp)
                        AutofillHints.newPassword
                      else
                        AutofillHints.password,
                    ],
                    maxLength: AuthInput.passwordMaxLength,
                    onSubmitted: (_) => _submit(),
                    errorText: _passwordError,
                    trailing: AuthVisibilityToggle(
                      visible: _showPassword,
                      onChanged: (v) => setState(() => _showPassword = v),
                    ),
                  ),
                  if (!signUp)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _LinkButton(
                        key: const Key('sign_in_forgot'),
                        label: l10n.authForgotPassword,
                        onPressed: enabled
                            ? () {
                                if (_validEmail()) {
                                  widget.onForgotPassword(_email.text.trim());
                                }
                              }
                            : null,
                      ),
                    ),
                  if (widget.error case final error? when error.isNotEmpty) ...[
                    SizedBox(height: AppDimens.lg),
                    Text(
                      error,
                      key: const Key('sign_in_error'),
                      style: AppTextStyles.body.copyWith(color: scheme.error),
                    ),
                  ],
                  if (widget.notice case final notice?) ...[
                    SizedBox(height: AppDimens.lg),
                    Text(notice, key: const Key('sign_in_notice')),
                  ],
                  SizedBox(height: AppDimens.xl),
                  AppButton.primary(
                    key: const Key('sign_in_submit'),
                    wrap: true,
                    label: signUp
                        ? l10n.authSignUpButton
                        : l10n.authSignInButton,
                    onPressed: enabled ? _submit : null,
                    busy: widget.busy,
                  ),
                  if (!signUp) ...[
                    SizedBox(height: AppDimens.sm),
                    _FilledSecondary(
                      child: AppButton.secondary(
                        key: const Key('sign_in_send_link'),
                        wrap: true,
                        label: l10n.authSendLink,
                        icon: AdaptiveIcons.mail(context),
                        onPressed: enabled
                            ? () {
                                if (_validEmail()) {
                                  widget.onSendLink(_email.text.trim());
                                }
                              }
                            : null,
                      ),
                    ),
                  ],
                  Center(
                    child: _LinkButton(
                      key: const Key('sign_in_switch_mode'),
                      label: signUp
                          ? l10n.authSwitchToSignIn
                          : l10n.authSwitchToSignUp,
                      onPressed: enabled
                          ? () => setState(
                              () => _mode = signUp
                                  ? SignInMode.signIn
                                  : SignInMode.signUp,
                            )
                          : null,
                    ),
                  ),
                  if (widget.onUseCode case final onUseCode?)
                    Center(
                      child: _LinkButton(
                        key: const Key('sign_in_use_code'),
                        label: l10n.emailCodeUseCode,
                        onPressed: enabled ? onUseCode : null,
                      ),
                    ),
                  if (widget.onApple != null || widget.onGoogle != null) ...[
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: AppDimens.lg),
                      child: Row(
                        children: [
                          const Expanded(child: _Hairline()),
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppDimens.sm,
                            ),
                            child: Text(l10n.authOr),
                          ),
                          const Expanded(child: _Hairline()),
                        ],
                      ),
                    ),
                    if (widget.onApple case final onApple?)
                      _FilledSecondary(
                        child: AppButton.secondary(
                          key: const Key('sign_in_apple'),
                          wrap: true,
                          label: l10n.authContinueWithApple,
                          icon: AdaptiveIcons.apple,
                          onPressed: enabled ? onApple : null,
                        ),
                      ),
                    if (widget.onGoogle case final onGoogle?) ...[
                      SizedBox(height: AppDimens.sm),
                      _FilledSecondary(
                        child: AppButton.secondary(
                          key: const Key('sign_in_google'),
                          wrap: true,
                          label: l10n.authContinueWithGoogle,
                          onPressed: enabled ? onGoogle : null,
                        ),
                      ),
                    ],
                  ],
                  if (widget.invite case final invite?
                      when !widget.inviteFirst) ...[
                    SizedBox(height: AppDimens.lg),
                    invite,
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A quiet text action (no outline) for the less common choices, so the
/// primary button and the sign-in link stay the clear actions.
class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return AppButton.text(label: label, wrap: true, onPressed: onPressed);
  }
}

/// A secondary action on a soft filled surface (no outline), as in the
/// approved auth direction.
class _FilledSecondary extends StatelessWidget {
  const _FilledSecondary({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AuthPalette.of(context).secondaryFill,
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
      ),
      child: child,
    );
  }
}

/// A one-pixel line in the theme's hairline color.
class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 1, child: ColoredBox(color: context.hk.line));
}
