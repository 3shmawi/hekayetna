import 'dart:async';
import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/features/export/data/audio_fetcher.dart';
import 'package:family_stories/features/export/data/export_cancel.dart';
import 'package:family_stories/features/export/data/export_files.dart';
import 'package:family_stories/features/export/data/export_zip.dart';
import 'package:family_stories/features/export/data/story_exporter.dart';
import 'package:family_stories/features/recording/data/storage_space.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

final exportFilesProvider = Provider<ExportFiles>(
  (ref) => ExportFiles(temporary: getTemporaryDirectory),
);

final audioFetcherProvider = Provider<AudioFetcher>(
  (ref) => HttpAudioFetcher(),
);

final zipOpenerProvider = Provider<ZipOpener>((ref) => IsolateZipSession.open);

final exportFreeBytesProvider = Provider<Future<int?> Function()>(
  (ref) => StorageSpace.freeBytes,
);

/// Hands the file to the system share sheet. [origin] anchors it on iPad.
typedef ShareArchive = Future<void> Function(String path, Rect? origin);

final shareArchiveProvider = Provider<ShareArchive>(
  (ref) =>
      (path, origin) => SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'application/zip')],
          sharePositionOrigin: origin,
        ),
      ),
);

final storyExporterProvider = Provider<StoryExporter>((ref) {
  final cache = ref.watch(audioCacheProvider);
  final remote = ref.watch(remoteStoryRepositoryProvider);
  return StoryExporter(
    stories: ref.watch(storyRepositoryProvider),
    family: ref.watch(familyRepositoryProvider),
    localPath: (id) async => await cache?.localPath(id),
    signUrl: remote.createAudioUrl,
    connection: ref.watch(connectionCheckProvider),
    files: ref.watch(exportFilesProvider),
    fetcher: ref.watch(audioFetcherProvider),
    openZip: ref.watch(zipOpenerProvider),
    freeBytes: ref.watch(exportFreeBytesProvider),
  );
});

/// What the page says will be included.
// ignore: specify_nonobvious_property_types
final exportPlanProvider = FutureProvider.autoDispose<ExportPlan>(
  (ref) async {
    refreshOnChange(ref, {RowKind.story});
    final space = await ref.watch(currentSpaceProvider.future);
    if (space == null) return const ExportPlan(stories: []);
    return await ref.watch(storyExporterProvider).plan(space.id);
  },
  // The page has its own Retry.
  retry: (_, _) => null,
);

sealed class ExportState {
  const ExportState();
}

class ExportIdle extends ExportState {
  const ExportIdle();
}

class ExportRunning extends ExportState {
  const ExportRunning({this.done = 0, this.total = 0, this.packing = false});

  final int done;
  final int total;
  final bool packing;
}

class ExportReady extends ExportState {
  const ExportReady({
    required this.path,
    required this.total,
    required this.missing,
    this.shared = false,
  });

  final String path;
  final int total;
  final int missing;
  final bool shared;
}

class ExportStopped extends ExportState {
  const ExportStopped(this.reason, {this.neededBytes = 0});

  final ExportFailure reason;

  /// Set when the check before starting found too little room.
  final int neededBytes;
}

/// The one export of the app. It goes on when its page is left, while the
/// app is open.
final exportControllerProvider =
    NotifierProvider<ExportController, ExportState>(ExportController.new);

class ExportController extends Notifier<ExportState> {
  ExportCancel? _cancel;

  @override
  ExportState build() {
    ref.onDispose(() => _cancel?.cancel());
    return const ExportIdle();
  }

  /// The bytes to ask about first, when they would use mobile data.
  Future<int?> mobileBytesToAsk() async {
    if (await ref.read(connectionCheckProvider)() != ConnectionKind.mobile) {
      return null;
    }
    try {
      final space = await ref.read(currentSpaceProvider.future);
      if (space == null) return null;
      final plan = await ref.read(storyExporterProvider).plan(space.id);
      return plan.missingBytes > 0 ? plan.missingBytes : null;
    } on Object {
      // The run itself says what is wrong, and never uses mobile data
      // without this answer.
      return null;
    }
  }

  Future<void> start(AppLocalizations l10n, {bool allowMobile = false}) async {
    if (state is ExportRunning) return;
    final cancel = _cancel = ExportCancel();
    state = const ExportRunning();
    unawaited(Analytics.capture('archive_export_started'));
    bool current() => ref.mounted && !cancel.isCancelled;
    try {
      final space = await ref.read(currentSpaceProvider.future);
      if (!current()) return;
      if (space == null) {
        state = const ExportIdle();
        return;
      }
      final result = await ref
          .read(storyExporterProvider)
          .run(
            space,
            l10n: l10n,
            cancel: cancel,
            allowMobile: allowMobile,
            onProgress: (done, total, {packing = false}) {
              if (current()) {
                state = ExportRunning(
                  done: done,
                  total: total,
                  packing: packing,
                );
              }
            },
          );
      if (!current()) {
        if (result case ExportSucceeded(:final path)) {
          ExportFiles.delete(File(path));
        }
        return;
      }
      switch (result) {
        case ExportSucceeded(:final path, :final total, :final missing):
          state = ExportReady(path: path, total: total, missing: missing);
          unawaited(
            Analytics.capture('archive_export_finished', {
              'stories_bucket': _bucket(total),
              'missing': missing > 0,
            }),
          );
        case ExportFailed(:final reason, :final neededBytes):
          _stop(reason, neededBytes: neededBytes);
      }
    } on ExportCancelled {
      // Cancel already said so.
    } on NetworkFailure {
      if (current()) _stop(ExportFailure.offline);
    } on Object catch (error, stackTrace) {
      if (!current()) return;
      // The error itself may name files, and file names hold titles.
      unawaited(
        Monitoring.captureException(
          StateError('export failed: ${error.runtimeType}'),
          stackTrace,
        ),
      );
      _stop(ExportFailure.other);
    }
  }

  void _stop(ExportFailure reason, {int neededBytes = 0}) {
    state = ExportStopped(reason, neededBytes: neededBytes);
    unawaited(
      Analytics.capture('archive_export_failed', {'reason': reason.name}),
    );
  }

  /// Stops and deletes what was made, at once.
  Future<void> cancel() async {
    if (state is! ExportRunning) return;
    _cancel?.cancel();
    state = const ExportIdle();
    await ref.read(exportFilesProvider).wipe();
  }

  /// Back to the start: after sign-out, or to make a new file.
  void reset() {
    _cancel?.cancel();
    state = const ExportIdle();
  }

  /// Forgets a finished file that is gone (cleared by the system).
  void checkFile() {
    if (state case ExportReady(:final path) when !File(path).existsSync()) {
      state = const ExportIdle();
    }
  }

  Future<void> share(Rect? origin) async {
    checkFile();
    final ready = state;
    if (ready is! ExportReady) return;
    state = ExportReady(
      path: ready.path,
      total: ready.total,
      missing: ready.missing,
      shared: true,
    );
    await ref.read(shareArchiveProvider)(ready.path, origin);
  }

  static String _bucket(int n) => switch (n) {
    <= 10 => '0-10',
    <= 50 => '11-50',
    <= 200 => '51-200',
    _ => '200+',
  };
}
