import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/di/dependencies.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/sync/supabase_sync_remote.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/core/sync/sync_remote.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The on-device database; null while `local_first` is off, in demo mode and
/// in tests that don't set it.
final localStoreProvider = Provider<LocalStore?>(
  (ref) => Dependencies.localStore,
);

final syncRemoteProvider = Provider<SyncRemote>(
  (ref) => SupabaseSyncRemote(
    ref.watch(supabaseClientProvider),
    stories: ref.watch(remoteStoryRepositoryProvider),
    family: ref.watch(remoteFamilyRepositoryProvider),
  ),
);

/// Keeps the phone in step for the signed-in member; null when the app reads
/// from the network directly or nobody is signed in.
final syncEngineProvider = Provider<SyncEngine?>((ref) {
  final store = ref.watch(localStoreProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (store == null || userId == null) return null;
  final engine = SyncEngine(
    store: store,
    remote: ref.watch(syncRemoteProvider),
    userId: userId,
    report: (event, data) => unawaited(Analytics.capture(event, data)),
  );
  Future<void> leave() async {
    // A last chance for unsent changes, without holding up the sign-out.
    if ((await store.pendingOps()).isNotEmpty) {
      await engine.sync().timeout(
        const Duration(seconds: 5),
        onTimeout: () => null,
      );
    }
    // A run still waiting on a slow network doesn't hold up the sign-out
    // either: a disposed engine no longer writes what it pulled.
    await engine.dispose().timeout(
      const Duration(seconds: 5),
      onTimeout: () {},
    );
    await store.wipe();
  }

  Auth.beforeSignOut = leave;
  ref.onDispose(() {
    if (Auth.beforeSignOut == leave) Auth.beforeSignOut = null;
    unawaited(engine.dispose());
  });
  return engine;
});

/// Runs the provider again when rows of [kinds] change on the phone. The
/// old value stays on screen meanwhile.
void refreshOnChange(Ref ref, Set<RowKind> kinds) {
  final engine = ref.watch(syncEngineProvider);
  if (engine == null) return;
  final sub = engine.store.changes.listen((changed) {
    if (changed.any(kinds.contains)) ref.invalidateSelf();
  });
  ref.onDispose(sub.cancel);
}

/// Ids of the rows with a change the server doesn't have yet, for the
/// "Waiting to send" line.
final waitingToSendProvider = FutureProvider<Set<String>>((ref) async {
  final engine = ref.watch(syncEngineProvider);
  if (engine == null) return const {};
  refreshOnChange(ref, RowKind.values.toSet());
  return {for (final op in await engine.store.pendingOps()) op.rowId};
});
