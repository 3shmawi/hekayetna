import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/reminders_view.dart';
import 'package:family_stories/features/push/presentation/push_providers.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the system lets the app notify; null when it can't be known.
final FutureProvider<bool?> notificationsAllowedProvider =
    FutureProvider.autoDispose<bool?>((ref) async {
      try {
        return await ref.watch(notificationsProvider).enabled();
      } on Object catch (error, stackTrace) {
        unawaited(
          Monitoring.captureException(
            StateError('reminders failed: ${error.runtimeType}'),
            stackTrace,
          ),
        );
        return null;
      }
    }, retry: (_, _) => null);

/// Settings › Reminders (spec 15).
class RemindersPage extends ConsumerStatefulWidget {
  const RemindersPage({super.key});

  @override
  ConsumerState<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends ConsumerState<RemindersPage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the system settings.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(notificationsAllowedProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _allow() async {
    final notifications = ref.read(notificationsProvider);
    try {
      final granted = await notifications.requestPermission();
      unawaited(Analytics.capture('reminder_permission', {'granted': granted}));
      // Refused before: the system won't ask again.
      if (!granted) await notifications.openSettings();
    } on Object catch (error, stackTrace) {
      unawaited(
        Monitoring.captureException(
          StateError('reminders failed: ${error.runtimeType}'),
          stackTrace,
        ),
      );
    }
    if (!mounted) return;
    ref
      ..invalidate(notificationsAllowedProvider)
      ..read(notificationPermissionProvider.notifier).changed()
      // Plans again with the permission.
      ..read(reminderPromptProvider.notifier).rowShown();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(settingsControllerProvider.notifier);
    return RemindersView(
      settings: ref.watch(settingsControllerProvider),
      allowed: ref.watch(notificationsAllowedProvider).value,
      onMaster: (v) => controller.setRemindersOn(value: v),
      onKind: (kind, {required on}) =>
          controller.setReminderKind(kind.slug, on: on),
      onTime: controller.setReminderTime,
      onNames: (v) => controller.setReminderNames(value: v),
      onAllow: () => unawaited(_allow()),
      onPush: ref.watch(pushAvailableProvider)
          ? (v) => controller.setPushStories(value: v)
          : null,
    );
  }
}
