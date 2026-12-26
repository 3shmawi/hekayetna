import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/push/data/push_flag.dart';
import 'package:family_stories/features/push/domain/push_message.dart';
import 'package:family_stories/features/push/presentation/push_providers.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Push (spec 17): keeps this phone registered, syncs when something
/// arrives, says so in the app while it is open and opens what a tapped
/// notification was about. Without a push service it does nothing at all.
class PushListener extends ConsumerStatefulWidget {
  const PushListener({required this.router, required this.child, super.key});

  final GoRouter router;
  final Widget child;

  /// How long a tap waits for the story to arrive.
  static const syncWait = Duration(seconds: 5);

  @override
  ConsumerState<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends ConsumerState<PushListener> {
  final _subscriptions = <StreamSubscription<Object?>>[];
  AppLifecycleListener? _lifecycle;
  Future<void> Function()? _release;
  Future<void>? _starting;
  PushMessage? _tapped;
  int _opening = 0;
  String? _refreshed;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    if (!ref.read(pushClientProvider).isAvailable) return;
    // Heard even with the flag off: a phone registered earlier still leaves
    // the server's list at sign-out.
    _release = ref.read(pushServiceProvider).release;
    Auth.releaseDevice = _release;
    _lifecycle = AppLifecycleListener(onResume: _later);
    widget.router.routerDelegate.addListener(_openSoon);
    ref
      ..listenManual(pushEnabledProvider, (_, _) => _later())
      ..listenManual(currentUserIdProvider, (_, _) => _later())
      ..listenManual(notificationPermissionProvider, (_, _) => _later())
      ..listenManual(
        settingsControllerProvider.select(
          (s) => (s.locale, s.reminderNames, s.pushStories),
        ),
        (_, _) => _later(),
      );
    _later();
  }

  @override
  void dispose() {
    if (_release != null) {
      if (Auth.releaseDevice == _release) Auth.releaseDevice = null;
      widget.router.routerDelegate.removeListener(_openSoon);
    }
    _lifecycle?.dispose();
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    super.dispose();
  }

  void _openSoon() {
    if (_tapped != null) _later();
  }

  /// Once after the current frame: providers and the router are settled then.
  void _later() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _scheduled = false;
        if (mounted) unawaited(_run());
      })
      ..scheduleFrame();
  }

  static void _report(Object error, StackTrace stackTrace) {
    unawaited(
      Monitoring.captureException(
        StateError('push failed: ${error.runtimeType}'),
        stackTrace,
      ),
    );
  }

  Future<void> _run() async {
    try {
      await _update();
    } on Object catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<void> _update() async {
    final enabled = ref.read(pushEnabledProvider).value;
    if (enabled == null) return;
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      // Never carried over to whoever signs in next; and a session that
      // ended without a sign-out here is cleaned up, flag on or off.
      _tapped = null;
      await _tell(null, wanted: null);
      return;
    }
    if (!enabled) {
      _tapped = null;
      return;
    }
    await (_starting ??= _start());
    if (!mounted) return;
    unawaited(_openTapped());
    final wanted = ref.read(settingsControllerProvider).pushStories
        ? await ref.read(notificationsProvider).enabled()
        : false;
    if (!mounted || ref.read(currentUserIdProvider) != userId) return;
    await _tell(userId, wanted: wanted);
  }

  Future<void> _tell(String? userId, {required bool? wanted}) {
    final token = _refreshed;
    _refreshed = null;
    return ref
        .read(pushServiceProvider)
        .sync(
          userId: userId,
          wanted: wanted,
          locale: _l10n.localeName,
          showNames: ref.read(settingsControllerProvider).reminderNames,
          refreshed: token,
        );
  }

  AppLocalizations get _l10n {
    final code =
        ref.read(settingsControllerProvider).locale?.languageCode ??
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return lookupAppLocalizations(Locale(code == 'ar' ? 'ar' : 'en'));
  }

  /// Sets the push service up once and reads what started the app, once.
  Future<void> _start() async {
    final client = ref.read(pushClientProvider);
    try {
      await client.init();
      _subscriptions.addAll([
        client.tokenRefreshes.listen((token) {
          _refreshed = token;
          _later();
        }),
        client.foreground.listen(_onForeground),
        client.opened.listen(_onOpened),
      ]);
      final launch = await client.launchMessage();
      if (launch != null) _onOpened(launch);
    } on Object catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  bool get _listening =>
      mounted &&
      (ref.read(pushEnabledProvider).value ?? false) &&
      ref.read(currentUserIdProvider) != null;

  void _onForeground(Map<String, Object?> data) {
    final message = PushMessage.parse(data);
    if (message == null || !_listening) return;
    unawaited(Analytics.capture('push_received', {'type': message.type.slug}));
    unawaited(ref.read(syncEngineProvider)?.sync());
    if (ref.read(elderActiveProvider) ?? false) return;
    final l10n = _l10n;
    showOverlayMessage(
      widget.router.routerDelegate.navigatorKey.currentState?.overlay,
      switch (message.type) {
        PushType.newStory => l10n.pushNewStory,
        PushType.memberJoined => l10n.pushMemberJoined,
      },
      actionLabel: l10n.pushOpen,
      onAction: () => _open(message),
    );
  }

  void _onOpened(Map<String, Object?> data) {
    final message = PushMessage.parse(data);
    if (message != null && mounted) _open(message);
  }

  void _open(PushMessage message) {
    if (!_listening) return;
    _tapped = message;
    _later();
  }

  /// Opens the tapped notification once the app is past its first screens.
  Future<void> _openTapped() async {
    final message = _tapped;
    if (message == null) return;
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    if (path.isEmpty ||
        path == AppRoutes.welcome ||
        path == AppRoutes.signIn ||
        path == AppRoutes.newPassword) {
      return;
    }
    _tapped = null;
    final mine = ++_opening;
    final userId = ref.read(currentUserIdProvider);
    unawaited(Analytics.capture('push_opened', {'type': message.type.slug}));
    final target = await _target(message);
    // A newer tap or another account wins.
    if (!mounted ||
        mine != _opening ||
        ref.read(currentUserIdProvider) != userId) {
      return;
    }
    widget.router.go(target);
  }

  /// Syncs first, then: the story when it is on the phone (or the server
  /// still shows it), else Home.
  Future<String> _target(PushMessage message) async {
    try {
      final engine = ref.read(syncEngineProvider);
      await engine?.sync().timeout(
        PushListener.syncWait,
        onTimeout: () => null,
      );
      if (!mounted) return AppRoutes.home;
      final id = message.storyId;
      if (id == null) return AppRoutes.family;
      if (engine != null) {
        return await engine.store.row(RowKind.story, id) == null
            ? AppRoutes.home
            : AppRoutes.storyDetail(id);
      }
      final result = await ref
          .read(storyRepositoryProvider)
          .getStory(id)
          .timeout(PushListener.syncWait);
      return switch (result) {
        Success(value: != null) => AppRoutes.storyDetail(id),
        _ => AppRoutes.home,
      };
    } on Object catch (error, stackTrace) {
      _report(error, stackTrace);
      return AppRoutes.home;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
