import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lets the user pick a recording already on their phone and imports it as
/// a draft. Returns the draft, or `null` when they cancelled or the file
/// can't be used (the reason is shown as a message). Used by the record
/// screen ("Upload a recording") and the save screen ("Choose another
/// file").
Future<StoryDraft?> pickAndImportRecording(
  BuildContext context,
  WidgetRef ref, {
  String? narratorPersonId,
  String? topic,
  String? aboutPersonId,
}) async {
  final picked = await ref.read(audioFilePickerProvider).pick();
  if (picked == null || !context.mounted) return null;
  final l10n = context.l10n;
  showAppMessage(context, l10n.uploadPreparing);
  final result = await ref
      .read(audioFileImporterProvider)
      .import(
        picked,
        narratorPersonId: narratorPersonId,
        topic: topic,
        aboutPersonId: aboutPersonId,
      );
  switch (result) {
    case Success(:final value):
      unawaited(
        Analytics.capture('recording_file_imported', {
          'format': value.segments.first.path.split('.').last,
          'minutes_bucket': _minutesBucket(value.duration),
        }),
      );
      return value;
    case Failed(:final failure):
      unawaited(
        Analytics.capture('recording_file_import_failed', {
          'reason': switch (failure) {
            AudioFileFailure(:final reason) => reason.name,
            _ => 'other',
          },
        }),
      );
      if (context.mounted) showAppMessage(context, failure.message(l10n));
      return null;
  }
}

/// "0-5", "5-15", "15-30", "30+": no exact lengths in analytics.
String _minutesBucket(Duration d) => switch (d.inMinutes) {
  < 5 => '0-5',
  < 15 => '5-15',
  < 30 => '15-30',
  _ => '30+',
};
