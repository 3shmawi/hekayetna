import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/family/domain/invite_text.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// "Paste your invite": one field for a code, a link or the whole message, a
/// paste button (Android; iOS uses the field's system Paste menu) and the
/// action. Only a single valid code ever leaves it.
class InviteEntry extends StatefulWidget {
  const InviteEntry({
    required this.buttonLabel,
    required this.onCode,
    this.busy = false,
    this.primary = true,
    super.key,
  });

  final String buttonLabel;

  /// The code, and how it got here: `paste` (a link or a message) or `code`
  /// (typed on its own).
  final void Function(InviteCode code, String via) onCode;
  final bool busy;
  final bool primary;

  @override
  State<InviteEntry> createState() => _InviteEntryState();
}

class _InviteEntryState extends State<InviteEntry> {
  final _text = TextEditingController();
  var _invalid = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.busy) return;
    final code = extractInviteCode(_text.text);
    setState(() => _invalid = code == null);
    if (code == null) return;
    final typed = InviteCode.parse(_text.text) != null;
    widget.onCode(code, typed ? 'code' : 'paste');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          fieldKey: const Key('invite_text'),
          controller: _text,
          label: l10n.invitePasteField,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: inviteTextMaxLength,
          errorText: _invalid ? l10n.invitePasteNotFound : null,
          onChanged: (_) {
            if (_invalid) setState(() => _invalid = false);
          },
          onSubmitted: (_) => _submit(),
        ),
        SizedBox(height: AppDimens.xs),
        Text(
          l10n.invitePasteHint,
          style: AppTextStyles.caption.copyWith(color: scheme.onSurfaceVariant),
        ),
        AdaptivePasteButton(
          label: l10n.invitePasteButton,
          onPasted: (value) {
            _text.text = value.length > inviteTextMaxLength
                ? value.substring(0, inviteTextMaxLength)
                : value;
            setState(() => _invalid = extractInviteCode(value) == null);
          },
        ),
        SizedBox(height: AppDimens.sm),
        if (widget.primary)
          AppButton.primary(
            key: const Key('invite_continue'),
            wrap: true,
            label: widget.buttonLabel,
            busy: widget.busy,
            onPressed: widget.busy ? null : _submit,
          )
        else
          AppButton.secondary(
            key: const Key('invite_continue'),
            wrap: true,
            label: widget.buttonLabel,
            busy: widget.busy,
            onPressed: widget.busy ? null : _submit,
          ),
      ],
    );
  }
}
