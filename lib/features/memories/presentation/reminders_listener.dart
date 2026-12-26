import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/notifications/notifications.dart';
import 'package:family_stories/core/notifications/reminder_planner.dart';
import 'package:family_stories/core/privacy/consent.dart';
import 'package:family_stories/core/privacy/consent_sheet.dart';
import 'package:family_stories/core/review/review_prompt.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/data/memory_feedback_store.dart';
import 'package:family_stories/features/memories/domain/memory_link.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/memory_copy.dart';
import 'package:family_stories/features/memories/presentation/reminder_ask_sheet.dart';
import 'package:family_stories/features/push/presentation/push_providers.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the scheduled reminders right (spec 15): replanned on open, on
/// resume, after a sync and when data, settings or language change; cancelled
/// on sign-out, with the switch or the flag off and in elder mode. Also opens
/// a tapped reminder, once, and asks for the permission at the right moment.
class RemindersListener extends ConsumerStatefulWidget {
  const RemindersListener({
    required this.router,
    required this.child,
    super.key,
  });

  final GoRouter router;
  final Widget child;

  /// Set once the permission sheet was shown.
  static const askedKey = 'reminders.asked';

  @override
  ConsumerState<RemindersListener> createState() => _RemindersListenerState();
}

class _RemindersListenerState extends ConsumerState<RemindersListener>
    with WidgetsBindingObserver {
  MemoryLink? _tapped;
  bool _initialised = false;
  Future<void>? _initialising;
  bool _asking = false;
  bool _scheduled = false;
  StreamSubscription<void>? _synced;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycle = AppLifecycleListener(onResume: _resumed);
    widget.router.routerDelegate.addListener(_later);
    ref
      ..listenManual(memoriesEnabledProvider, (_, _) => _later())
      ..listenManual(currentUserIdProvider, (_, _) => _later())
      ..listenManual(elderActiveProvider, (_, _) => _later())
      ..listenManual(settingsControllerProvider, (_, _) => _later())
      ..listenManual(reminderPromptProvider, (_, _) => _later())
      ..listenManual(pushAvailableProvider, (_, _) => _later())
      ..listenManual(syncEngineProvider, (_, engine) {
        unawaited(_synced?.cancel());
        _synced = engine?.completed.listen((_) => _later());
      }, fireImmediately: true);
    _later();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    widget.router.routerDelegate.removeListener(_later);
    unawaited(_synced?.cancel());
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => _later();

  void _resumed() {
    ref.invalidate(finishedStoriesProvider);
    _later();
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

  ProviderSubscription<AsyncValue<MemoryInputs?>>? _inputs;

  Future<void> _run() async {
    try {
      await _update();
    } on Object catch (error, stackTrace) {
      unawaited(
        Monitoring.captureException(
          StateError('reminders failed: ${error.runtimeType}'),
          stackTrace,
        ),
      );
    }
  }

  Future<void> _update() async {
    final enabled = ref.read(memoriesEnabledProvider).value;
    if (enabled == null) return;
    final scheduler = ref.read(reminderSchedulerProvider);
    final userId = ref.read(currentUserIdProvider);
    final elder = ref.read(elderActiveProvider);
    final settings = ref.read(settingsControllerProvider);
    if (userId == null) {
      _tapped = null;
      await PrefsMemoryFeedbackStore().clear();
    }
    if (!enabled ||
        userId == null ||
        (elder ?? false) ||
        !settings.remindersOn) {
      // Nothing is read for reminders while they are off.
      _inputs?.close();
      _inputs = null;
      if (!enabled) _tapped = null;
      await scheduler.cancelAll();
      if (!mounted) return;
      if (enabled && userId != null) {
        await _listenForTaps();
        if (mounted) _openTapped();
      }
      // Push asks the same question, with or without reminders.
      if (mounted && userId != null && elder == false && _pushWanted) {
        await _maybeAsk(reminders: false);
      }
      return;
    }
    if (elder == null) return;
    await _listenForTaps();
    if (!mounted) return;
    _openTapped();
    // Reading starts only here, and its changes plan again.
    _inputs ??= ref.listenManual(memoryInputsProvider, (_, _) => _later());
    final inputs = _inputs!.read();
    if (inputs is AsyncData<MemoryInputs?>) {
      final data = inputs.value;
      if (data == null) {
        await scheduler.cancelAll();
      } else {
        unawaited(_replan(data));
      }
    }
    if (mounted) await _maybeAsk();
  }

  bool get _pushWanted =>
      ref.read(pushAvailableProvider) &&
      ref.read(settingsControllerProvider).pushStories;

  AppLocalizations get _l10n {
    final code =
        ref.read(settingsControllerProvider).locale?.languageCode ??
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return lookupAppLocalizations(Locale(code == 'ar' ? 'ar' : 'en'));
  }

  Future<void> _replan(MemoryInputs inputs) {
    final settings = ref.read(settingsControllerProvider);
    final clock = ref.read(homeClockProvider);
    final l10n = _l10n;
    final locale = Locale(l10n.localeName);
    final names = {for (final p in inputs.persons) p.id: p.fullName};
    return ref
        .read(reminderSchedulerProvider)
        .replan(
          (location, {required skipToday}) => (
            plan: planReminders(
              now: clock(),
              minutes: settings.reminderMinutes,
              location: location,
              skipToday: skipToday,
              candidatesFor: (day) => [
                for (final m in inputs.pick(day, limit: 50))
                  // Anniversaries and birthdays are told on the day itself, so
                  // one date is not repeated for a week.
                  if (m.isDay &&
                      !settings.reminderKindsOff.contains(m.kind.slug))
                    ReminderCandidate(
                      key: m.key,
                      wins: m.kind.wins,
                      payload: memoryPayload(m),
                      body: reminderBody(
                        l10n,
                        locale,
                        m,
                        names,
                        withNames: settings.reminderNames,
                      ),
                    ),
              ],
            ),
            text: (body) => ReminderText(
              title: l10n.appTitle,
              body: body,
              channelName: l10n.reminderChannel,
              channelDescription: l10n.reminderChannelDescription,
            ),
          ),
        );
  }

  /// Sets the plugin up once and reads what started the app, once.
  Future<void> _listenForTaps() => _initialising ??= () async {
    final notifications = ref.read(notificationsProvider);
    try {
      await notifications.init(_onTap);
      _onTap(await notifications.launchPayload());
    } on Object catch (error, stackTrace) {
      // Reported once; the app and its Home row work without reminders.
      unawaited(
        Monitoring.captureException(
          StateError('reminders failed: ${error.runtimeType}'),
          stackTrace,
        ),
      );
    }
    _initialised = true;
  }();

  void _onTap(String? payload) {
    final link = parseMemoryPayload(payload);
    if (link == null || !mounted) return;
    _tapped = link;
    if (_initialised) _later();
  }

  /// Opens the tapped reminder once the app is past its first screens.
  void _openTapped() {
    final link = _tapped;
    if (link == null) return;
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    if (path.isEmpty ||
        path == AppRoutes.welcome ||
        path == AppRoutes.signIn ||
        path == AppRoutes.newPassword) {
      return;
    }
    _tapped = null;
    unawaited(
      Analytics.capture('memory_opened', {
        'kind': link.kind.slug,
        'from': 'notification',
      }),
    );
    widget.router.go(AppRoutes.memory(link.kind.slug, link.id));
  }

  /// A navigator's own context, when nothing is open on top of its pages.
  BuildContext? _clearContext() {
    final root = widget.router.routerDelegate.navigatorKey.currentState;
    if (root == null) return null;
    bool popupOn(NavigatorState? navigator) {
      var popup = false;
      navigator?.popUntil((route) {
        popup = route is PopupRoute;
        return true;
      });
      return popup;
    }

    final shell = widget.router.configuration.routes
        .whereType<StatefulShellRoute>()
        .firstOrNull;
    final branches = shell?.branches ?? const <StatefulShellBranch>[];
    if (popupOn(root) ||
        branches.any((b) => popupOn(b.navigatorKey.currentState))) {
      return null;
    }
    return root.context;
  }

  /// The permission sheet: once, on Home, after a story was sent or the row
  /// appeared, never at the first launch and never over something else.
  Future<void> _maybeAsk({bool reminders = true}) async {
    final request = ref.read(reminderPromptProvider);
    if (_asking || !(request.sent || request.row)) return;
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    if (path != AppRoutes.home) return;
    if (ConsentListener.isNeeded &&
        Consent.analytics.value == ConsentChoice.unknown) {
      return;
    }
    _asking = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(RemindersListener.askedKey) ?? false) return;
      if (!request.sent && ReviewPrompt.launches(prefs) < 2) return;
      final notifications = ref.read(notificationsProvider);
      if (await notifications.enabled() != false) return;
      if (!mounted) return;
      final context = _clearContext();
      if (context == null) return;
      await prefs.setBool(RemindersListener.askedKey, true);
      if (!context.mounted) return;
      final yes = await showAppSheet<bool>(
        context,
        builder: (_) =>
            ReminderAskSheet(reminders: reminders, push: _pushWanted),
      );
      if (yes != true || !mounted) return;
      final granted = await notifications.requestPermission();
      unawaited(Analytics.capture('reminder_permission', {'granted': granted}));
      if (!mounted) return;
      ref.read(notificationPermissionProvider.notifier).changed();
      _later();
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
