import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/legal/legal_links.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/elder/presentation/elder_setup_sheet.dart';
import 'package:family_stories/features/export/data/export_flag.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/settings/presentation/settings_view.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_actions.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(settingsControllerProvider.notifier);
    final words = ref.watch(transcriptionSettingsProvider).value;
    return SettingsView(
      words: words,
      onWordsChanged: (on) => unawaited(
        setWordsEnabled(
          context,
          ref,
          on: on,
          service: words?.providerName ?? '',
        ),
      ),
      onDeleteWords: () => unawaited(deleteAllWords(context, ref)),
      settings: ref.watch(settingsControllerProvider),
      onLocaleChanged: controller.setLocale,
      onThemeModeChanged: controller.setThemeMode,
      onOpenStorage: ref.watch(audioLibraryProvider) == null
          ? null
          : () => unawaited(context.push<void>(AppRoutes.storage)),
      onExport:
          (ref.watch(exportArchiveEnabledProvider).value ?? false) &&
              ref.watch(currentUserIdProvider) != null
          ? () => unawaited(context.push<void>(AppRoutes.export))
          : null,
      onElderMode: (ref.watch(elderModeEnabledProvider).value ?? false)
          ? () => unawaited(turnOnElderMode(context, ref))
          : null,
      onReminders: (ref.watch(memoriesEnabledProvider).value ?? false)
          ? () => unawaited(context.push<void>(AppRoutes.reminders))
          : null,
      onOpenPrivacy: _open(LegalLinks.privacy),
      onOpenTerms: _open(LegalLinks.terms),
      onOpenLicenses: () => showLicensePage(context: context),
    );
  }
}

/// Opens [url] in the browser; null (row hidden) while there's no website.
VoidCallback? _open(Uri? url) =>
    url == null ? null : () => unawaited(openLegalPage(url));
