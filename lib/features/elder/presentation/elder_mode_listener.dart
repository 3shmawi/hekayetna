import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/router/elder_redirect.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/elder/presentation/elder_providers.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Keeps [ElderMode.active] (what the router reads) in step with the flag and
/// the stored person, and clears the mode when it could trap someone: signed
/// out, account deleted, or the person is no longer in the family.
class ElderModeListener extends ConsumerStatefulWidget {
  const ElderModeListener({
    required this.router,
    required this.child,
    super.key,
  });

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<ElderModeListener> createState() => _ElderModeListenerState();
}

class _ElderModeListenerState extends ConsumerState<ElderModeListener> {
  @override
  void initState() {
    super.initState();
    ref
      ..listenManual(
        elderActiveProvider,
        (_, active) => _later(() => _apply(active)),
        fireImmediately: true,
      )
      ..listenManual(currentUserIdProvider, (_, userId) {
        if (userId == null) _later(_signedOut);
      }, fireImmediately: true)
      ..listenManual(elderPersonGoneProvider, (_, gone) {
        if (gone.value ?? false) _later(_clear);
      }, fireImmediately: true);
  }

  /// Providers and the router must not change while widgets are building.
  void _later(VoidCallback action) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) action();
      })
      ..scheduleFrame();
  }

  void _apply(bool? active) {
    if (active == null) return; // the flag has not answered yet
    if (ElderMode.active.value == active) return;
    ElderMode.active.value = active;
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    if (active && !elderAllows(path)) {
      widget.router.go(AppRoutes.elderHome);
    } else if (!active && isElderPath(path)) {
      widget.router.go(AppRoutes.home);
    }
  }

  void _clear() {
    if (ref.read(settingsControllerProvider).elderPersonId == null) return;
    ref.read(settingsControllerProvider.notifier).clearElderMode();
    unawaited(Analytics.capture('elder_mode_disabled'));
  }

  Future<void> _signedOut() async {
    _clear();
    // What one member heard is not the next one's.
    final store = await ref.read(elderHeardStoreProvider.future);
    await store.clear();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
