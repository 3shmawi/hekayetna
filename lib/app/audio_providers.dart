import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/listening_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Override in tests: there is no connectivity plugin there.
final connectionCheckProvider = Provider<Future<ConnectionKind> Function()>(
  (ref) => ConnectivityStatus.currentKind,
);

/// Stories kept on this phone for the signed-in member (spec 14); null while
/// `audio_cache` is off, without the local database, or signed out.
final audioLibraryProvider = Provider<AudioLibrary?>((ref) {
  final setup = ref.watch(audioSetupProvider);
  if (setup == null) return null;
  final engine = ref.watch(syncEngineProvider);
  if (engine == null || ref.watch(currentUserIdProvider) == null) return null;
  final remote = ref.watch(remoteStoryRepositoryProvider);
  final library = AudioLibrary(
    store: engine.store,
    cache: setup.cache,
    downloader: setup.downloader,
    signUrl: remote.createAudioUrl,
    remoteSize: remote.audioSize,
    connection: ref.watch(connectionCheckProvider),
    policy: () => ref.read(settingsControllerProvider).downloadPolicy,
    limitBytes: () => ref.read(settingsControllerProvider).storageLimit.bytes,
    report: (event, data) => unawaited(Analytics.capture(event, data)),
  );
  final synced = engine.completed.listen((_) => unawaited(library.afterSync()));
  ref
    ..listen(
      settingsControllerProvider.select(
        (s) => (s.storageLimit, s.downloadPolicy),
      ),
      (_, _) => unawaited(library.settingsChanged()),
    )
    ..onDispose(() {
      unawaited(synced.cancel());
      unawaited(library.dispose());
    });
  return library;
});

/// What is on the phone; null while the library is off.
final audioShelfProvider =
    NotifierProvider<AudioShelfNotifier, AsyncValue<AudioShelf>?>(
      AudioShelfNotifier.new,
    );

class AudioShelfNotifier extends Notifier<AsyncValue<AudioShelf>?> {
  @override
  AsyncValue<AudioShelf>? build() {
    final library = ref.watch(audioLibraryProvider);
    if (library == null) return null;
    void changed() => state = library.shelf.value;
    library.shelf.addListener(changed);
    ref.onDispose(() => library.shelf.removeListener(changed));
    return library.shelf.value;
  }
}

/// Null without the library: resuming needs only the local store.
final listeningStoreProvider = Provider<ListeningStore?>((ref) {
  final library = ref.watch(audioLibraryProvider);
  return library == null ? null : ListeningStore(library.store.database);
});

/// Where this member stopped in a story.
final FutureProviderFamily<Duration?, String> resumePositionProvider =
    FutureProvider.family<Duration?, String>(
      (ref, storyId) async =>
          await ref.watch(listeningStoreProvider)?.position(storyId),
    );
