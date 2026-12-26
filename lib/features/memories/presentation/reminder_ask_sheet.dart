import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Asked once, before the system's own permission question (spec 15). Pops
/// true when the member wants reminders.
class ReminderAskSheet extends StatelessWidget {
  const ReminderAskSheet({this.reminders = true, this.push = false, super.key});

  /// Whether reminders are what is offered; false when only push is.
  final bool reminders;

  /// Push is there too (spec 17): one question for both.
  final bool push;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
              reminders ? l10n.reminderAskTitle : l10n.pushAskTitle,
              style: AppTextStyles.title,
            ),
          ),
          SizedBox(height: AppDimens.sm),
          Text(
            reminders ? l10n.reminderAskBody : l10n.pushAskBody,
            style: AppTextStyles.body,
          ),
          if (reminders && push) ...[
            SizedBox(height: AppDimens.sm),
            Text(l10n.pushAskAlso, style: AppTextStyles.body),
          ],
          SizedBox(height: AppDimens.xl),
          AdaptiveButton(
            key: const Key('reminder_ask_yes'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(reminders ? l10n.reminderAskYes : l10n.pushAskYes),
          ),
          SizedBox(height: AppDimens.sm),
          TextButton(
            key: const Key('reminder_ask_no'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.reminderAskNo),
          ),
        ],
      ),
    );
  }
}
