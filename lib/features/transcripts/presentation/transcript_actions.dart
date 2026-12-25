import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the creator may do about a story's words: nothing while the family
/// has them off and the story has none.
List<StoryMenuAction> wordsMenuActions(
  StoryWords? words,
  TranscriptionSettings? settings,
) {
  if (words == null || !(words.familyEnabled || words.status != null)) {
    return const [];
  }
  if (words.optedOut) return const [StoryMenuAction.includeInWords];
  return [
    if (words.status == null &&
        words.familyEnabled &&
        (settings?.providerName.isNotEmpty ?? false))
      StoryMenuAction.writeWords,
    StoryMenuAction.leaveOutOfWords,
  ];
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool destructive = false,
}) async {
  final yes = await showAppSheet<bool>(
    context,
    builder: (sheet) {
      void pop() => Navigator.of(sheet).pop(true);
      return SingleChildScrollView(
        padding: EdgeInsets.all(AppDimens.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppTextStyles.headline),
            SizedBox(height: AppDimens.sm),
            Text(body, style: AppTextStyles.body),
            SizedBox(height: AppDimens.lg),
            if (destructive)
              AppButton.destructive(
                key: const Key('words_confirm'),
                label: action,
                onPressed: pop,
              )
            else
              AppButton.primary(
                key: const Key('words_confirm'),
                label: action,
                onPressed: pop,
              ),
            SizedBox(height: AppDimens.sm),
            AppButton.secondary(
              label: sheet.l10n.cancel,
              onPressed: () => Navigator.of(sheet).pop(false),
            ),
          ],
        ),
      );
    },
  );
  return yes ?? false;
}

/// Asks the server for one story's words ("Write out the words" and "Try
/// again"). The recording leaves the app, so it says where to first.
Future<void> requestWords(
  BuildContext context,
  WidgetRef ref,
  String storyId,
  String service,
) async {
  final s = context.l10n;
  if (!await _confirm(
        context,
        title: s.transcriptRequestTitle,
        body: s.transcriptRequestBody(service),
        action: s.transcriptRequestConfirm,
      ) ||
      !context.mounted) {
    return;
  }
  final show = appMessenger(context);
  final result = await ref.read(transcriptRepositoryProvider).request(storyId);
  if (!context.mounted) return;
  ref.invalidate(storyWordsProvider(storyId));
  show(switch (result) {
    Success(value: true) => s.transcriptRequested,
    Success() => s.transcriptRequestRefused,
    Failed(:final failure) => failure.message(s),
  });
}

Future<void> leaveOutOfWords(
  BuildContext context,
  WidgetRef ref,
  String storyId,
) async {
  final s = context.l10n;
  if (!await _confirm(
        context,
        title: s.transcriptLeaveOutTitle,
        body: s.transcriptLeaveOutBody,
        action: s.transcriptLeaveOutConfirm,
        destructive: true,
      ) ||
      !context.mounted) {
    return;
  }
  await _setOptOut(context, ref, storyId, optOut: true);
}

Future<void> includeInWords(
  BuildContext context,
  WidgetRef ref,
  String storyId,
) => _setOptOut(context, ref, storyId, optOut: false);

Future<void> _setOptOut(
  BuildContext context,
  WidgetRef ref,
  String storyId, {
  required bool optOut,
}) async {
  final s = context.l10n;
  final show = appMessenger(context);
  final result = await ref
      .read(transcriptRepositoryProvider)
      .setOptOut(storyId, optOut: optOut);
  if (!context.mounted) return;
  if (result case Failed(:final failure)) show(failure.message(s));
  ref
    ..invalidate(storyWordsProvider(storyId))
    ..invalidate(transcriptionSettingsProvider);
}

/// The family owner's switch. Turning it on asks for consent in plain words.
Future<void> setWordsEnabled(
  BuildContext context,
  WidgetRef ref, {
  required bool on,
  required String service,
}) async {
  final s = context.l10n;
  if (on &&
      (!await _confirm(
            context,
            title: s.transcriptConsentTitle,
            body: s.transcriptConsentBody(service),
            action: s.transcriptConsentConfirm,
          ) ||
          !context.mounted)) {
    return;
  }
  final space = ref.read(currentSpaceProvider).value;
  if (space == null) return;
  final show = appMessenger(context);
  final result = await ref
      .read(transcriptRepositoryProvider)
      .setEnabled(space.id, enabled: on);
  if (!context.mounted) return;
  switch (result) {
    case Failed(:final failure):
      show(failure.message(s));
    case Success():
      unawaited(
        Analytics.capture('transcription_enabled_changed', {'enabled': on}),
      );
  }
  ref.invalidate(transcriptionSettingsProvider);
}

Future<void> deleteAllWords(BuildContext context, WidgetRef ref) async {
  final s = context.l10n;
  if (!await _confirm(
        context,
        title: s.transcriptDeleteAllTitle,
        body: s.transcriptDeleteAllBody,
        action: s.transcriptDeleteAllConfirm,
        destructive: true,
      ) ||
      !context.mounted) {
    return;
  }
  final space = ref.read(currentSpaceProvider).value;
  if (space == null) return;
  final show = appMessenger(context);
  final result = await ref
      .read(transcriptRepositoryProvider)
      .deleteAll(space.id);
  if (!context.mounted) return;
  show(switch (result) {
    Success() => s.transcriptDeleted,
    Failed(:final failure) => failure.message(s),
  });
  ref.invalidate(transcriptionSettingsProvider);
}
