import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/ui/elder_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// The elder home (artboard IdeaElderMode): the name, two big buttons and
/// how to leave. Pure display.
class ElderHomeView extends StatelessWidget {
  const ElderHomeView({
    required this.name,
    required this.gender,
    required this.newStories,
    required this.question,
    required this.onTell,
    required this.onListen,
    required this.onTurnOff,
    super.key,
  });

  /// Null while the family is still being read.
  final String? name;

  /// `female`, `male` or `other`, for the Arabic wording.
  final String gender;

  /// Unheard family stories; the line is hidden at 0.
  final int newStories;
  final String? question;
  final VoidCallback onTell;
  final VoidCallback onListen;
  final VoidCallback onTurnOff;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final hk = context.hk;
    final scheme = Theme.of(context).colorScheme;
    final greeting = name == null
        ? s.elderGreetingPlain
        : s.elderGreeting(name!);
    return ElderScaffold(
      children: [
        // Held for two seconds, or the screen reader's action: a short tap
        // does nothing.
        Semantics(
          header: true,
          customSemanticsActions: {
            CustomSemanticsAction(label: s.elderOffAction): onTurnOff,
          },
          child: RawGestureDetector(
            key: const Key('elder_name'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            gestures: {
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    () => LongPressGestureRecognizer(
                      duration: AppDimens.elderLongPress,
                    ),
                    (r) => r.onLongPress = onTurnOff,
                  ),
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: AppDimens.elderTarget),
              child: Row(
                spacing: AppDimens.md,
                children: [
                  ExcludeSemantics(
                    child: PersonAvatar(
                      name: name ?? greeting,
                      size: AppDimens.elderAvatar,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting,
                          style: AppTextStyles.elderGreeting.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                        if (newStories > 0)
                          Text(
                            s.elderNewStories(
                              newStories,
                              localizedDigits(
                                '$newStories',
                                Localizations.localeOf(context),
                              ),
                            ),
                            style: AppTextStyles.elderBody.copyWith(
                              color: hk.inkSoft,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ElderButton(
          key: const Key('elder_tell'),
          label: s.elderTell,
          hint: question,
          icon: AdaptiveIcons.record(context),
          style: ElderButtonStyle.record,
          large: true,
          minHeight: AppDimens.elderTell,
          onPressed: onTell,
        ),
        ElderButton(
          key: const Key('elder_listen'),
          label: s.elderListen(gender),
          icon: AdaptiveIcons.play(context),
          large: true,
          minHeight: AppDimens.elderListen,
          onPressed: onListen,
        ),
        Text(
          s.elderOffHint(gender),
          textAlign: TextAlign.center,
          style: AppTextStyles.elderHint.copyWith(color: hk.inkSoft),
        ),
      ],
    );
  }
}

/// "Turn off elder mode?"; true to turn it off. Staying is the big choice.
Future<bool> confirmElderOff(BuildContext context, {String? setByName}) async {
  final off = await showDialog<bool>(
    context: context,
    builder: (dialog) {
      final s = dialog.l10n;
      final scheme = Theme.of(dialog).colorScheme;
      return elderTextScale(
        Dialog(
          insetPadding: EdgeInsets.all(AppDimens.lg),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(AppDimens.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: AppDimens.md,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    s.elderOffTitle,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.elderTitle.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                ElderMessage(s.elderOffBody),
                if (setByName != null) ElderMessage(s.elderOffSetBy(setByName)),
                ElderButton(
                  key: const Key('elder_keep_mode'),
                  label: s.elderOffKeep,
                  onPressed: () => Navigator.pop(dialog, false),
                ),
                ElderButton(
                  key: const Key('elder_turn_off'),
                  label: s.elderOffConfirm,
                  style: ElderButtonStyle.outline,
                  onPressed: () => Navigator.pop(dialog, true),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return off ?? false;
}
