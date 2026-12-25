import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/di/dependencies.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/media/audio_compressor.dart';
import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/media/transfer_remote.dart';
import 'package:family_stories/core/media/transfer_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final transferSetupProvider = Provider<TransferSetup?>(
  (ref) => Dependencies.transfers,
);

/// Whether a new story is sent through the queue (flag `fast_send`, and only
/// with the on-device database).
final fastSendProvider = Provider<bool>(
  (ref) =>
      (ref.watch(transferSetupProvider)?.fastSend ?? false) &&
      ref.watch(transferQueueProvider) != null,
);

/// What keeping stories on the phone needs; null while `audio_cache` is off.
final audioSetupProvider = Provider<AudioSetup?>((ref) => Dependencies.audio);

/// The audio files kept on this phone; null without the send queue and
/// without `audio_cache`.
final audioCacheProvider = Provider<AudioCache?>(
  (ref) =>
      ref.watch(transferSetupProvider)?.cache ??
      ref.watch(audioSetupProvider)?.cache,
);

final audioCompressorProvider = Provider<AudioCompressor>(
  (ref) => const NativeAudioCompressor(),
);

final transferRemoteProvider = Provider<TransferRemote>(
  (ref) => SupabaseTransferRemote(
    stories: ref.watch(remoteStoryRepositoryProvider),
    client: ref.watch(supabaseClientProvider),
    userId: ref.watch(currentUserIdProvider) ?? '',
  ),
);

/// Sends the signed-in member's stories; null when this start has no send
/// queue or nobody is signed in.
final transferQueueProvider = Provider<TransferQueue?>((ref) {
  final setup = ref.watch(transferSetupProvider);
  if (setup == null) return null;
  final engine = ref.watch(syncEngineProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (engine == null || userId == null) return null;
  final queue = TransferQueue(
    store: TransferStore(engine.store),
    compressor: ref.watch(audioCompressorProvider),
    uploader: setup.uploader,
    remote: ref.watch(transferRemoteProvider),
    cache: setup.cache,
    drafts: ref.watch(draftStoreProvider),
    userId: userId,
    drainOutbox: engine.sync,
    refreshSession: () async {
      await ref.read(supabaseClientProvider).auth.refreshSession();
    },
    report: (event, data) => unawaited(Analytics.capture(event, data)),
  );
  ref.onDispose(() => unawaited(queue.dispose()));
  return queue;
});

/// The state of every story being sent, by story id.
final transferStatesProvider =
    NotifierProvider<TransferStatesNotifier, Map<String, TransferState>>(
      TransferStatesNotifier.new,
    );

class TransferStatesNotifier extends Notifier<Map<String, TransferState>> {
  @override
  Map<String, TransferState> build() {
    final queue = ref.watch(transferQueueProvider);
    if (queue == null) return const {};
    void changed() => state = queue.states.value;
    queue.states.addListener(changed);
    ref.onDispose(() => queue.states.removeListener(changed));
    return queue.states.value;
  }
}
