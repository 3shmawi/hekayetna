import 'dart:async';

import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/settings/presentation/storage_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Settings › Storage (spec 14).
class StoragePage extends ConsumerWidget {
  const StoragePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(audioLibraryProvider);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    return StorageView(
      shelf: ref.watch(audioShelfProvider) ?? const AsyncValue.loading(),
      limit: settings.storageLimit,
      policy: settings.downloadPolicy,
      onLimitChanged: controller.setStorageLimit,
      onPolicyChanged: controller.setDownloadPolicy,
      onKeepEverything: (on) => unawaited(
        on ? library?.pin(PinScope.all) : library?.unpin(PinScope.all),
      ),
      onRemoveDownloaded: () => unawaited(library?.removeDownloaded()),
      onRetry: () => unawaited(library?.refresh()),
    );
  }
}
