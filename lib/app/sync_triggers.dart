import 'dart:async';

import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Starts a sync at the moments spec 12 names (app start, back to the
/// foreground, connection regained) and tells the user about a change the
/// server refused. Does nothing while there is no [SyncEngine].
class SyncTriggers extends ConsumerStatefulWidget {
  const SyncTriggers({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SyncTriggers> createState() => _SyncTriggersState();
}

class _SyncTriggersState extends ConsumerState<SyncTriggers> {
  late final AppLifecycleListener _lifecycle;
  SyncEngine? _engine;
  StreamSubscription<OutboxOp>? _refused;
  TransferQueue? _queue;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _sync, onPause: _leave);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_refused?.cancel());
    super.dispose();
  }

  /// Where the member stopped, in case the app is not opened again.
  void _leave() {
    if (ref.read(audioLibraryProvider) == null) return;
    ref.read(audioPlayerControllerProvider.notifier).savePosition();
  }

  void _sync() {
    unawaited(_engine?.sync());
    unawaited(_queue?.resume());
  }

  /// A new member brings a new engine.
  void _follow(SyncEngine? engine) {
    if (identical(engine, _engine)) return;
    unawaited(_refused?.cancel());
    _engine = engine;
    _refused = engine?.refused.listen(_tell);
    if (engine != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
    }
  }

  /// This widget sits above the navigator, so the message goes into the
  /// navigator's overlay.
  void _tell(OutboxOp op) {
    if (!mounted) return;
    final l10n = context.l10n;
    final title = op.payload['title'] ?? op.payload['full_name'];
    final engine = _engine;
    showOverlayMessage(
      rootNavigatorKey.currentState?.overlay,
      title is String && title.isNotEmpty
          ? l10n.changeNotSaved(title)
          : l10n.changeNotSavedGeneric,
      actionLabel: l10n.retry,
      onAction: () => unawaited(engine?.retryRefused(op)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final engine = ref.watch(syncEngineProvider);
    _follow(engine);
    // Without an engine the connectivity plugin is left alone.
    final queue = ref.watch(transferQueueProvider);
    if (!identical(queue, _queue)) {
      _queue = queue;
      if (queue != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => unawaited(queue.resume()),
        );
      }
    }
    // Watched so it hears the engine's first run.
    final library = engine == null ? null : ref.watch(audioLibraryProvider);
    if (library != null) {
      ref.listen(connectionKindProvider, (previous, next) {
        final before = previous?.value;
        if (before != null &&
            before != ConnectionKind.wifi &&
            next.value == ConnectionKind.wifi) {
          unawaited(library.afterSync());
        }
      });
    }
    if (engine != null) {
      ref.listen(onlineProvider, (previous, next) {
        if (previous?.value == false && next.value == true) _sync();
      });
    }
    return widget.child;
  }
}
