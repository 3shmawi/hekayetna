import 'dart:async';

import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/notifications/notifications.dart';
import 'package:family_stories/core/notifications/reminder_planner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// The plan to schedule and the words for it.
typedef ReminderPlanBuilder =
    ({List<PlannedReminder> plan, ReminderText Function(String body) text})
    Function(tz.Location? location, {required bool skipToday});

/// Cancel-then-schedule, one run at a time, so two runs never interleave. A
/// newer request makes an older one stop. Nothing here ever throws.
class ReminderScheduler {
  ReminderScheduler({
    required this.notifications,
    Future<SharedPreferences> Function()? preferences,
    DateTime Function()? clock,
  }) : _preferences = preferences ?? SharedPreferences.getInstance,
       _clock = clock ?? DateTime.now;

  final Notifications notifications;
  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _clock;

  /// Set while anything may be scheduled: without it, cancelling touches no
  /// plugin at all.
  static const scheduledKey = 'reminders.scheduled';

  /// The day a reminder was already shown: no second one that day.
  static const shownKey = 'reminders.shown_day';

  /// When the first reminder of the last plan is due.
  static const nextKey = 'reminders.next_at';

  Future<void> _tail = Future.value();
  int _generation = 0;

  Future<void> _queue(Future<void> Function() job) =>
      _tail = _tail.then((_) async {
        try {
          await job();
        } on Object catch (error, stackTrace) {
          // The message can carry what was being scheduled: the type only.
          unawaited(
            Monitoring.captureException(
              StateError('reminders failed: ${error.runtimeType}'),
              stackTrace,
            ),
          );
        }
      });

  /// Replaces everything waiting with the plan from [build].
  Future<void> replan(ReminderPlanBuilder build) {
    final mine = ++_generation;
    bool stale() => mine != _generation;
    return _queue(() async {
      if (stale()) return;
      final prefs = await _preferences();
      final location = await _location();
      // A reminder that is already due was shown today: no second one.
      final now = _clock();
      final next = DateTime.fromMillisecondsSinceEpoch(
        prefs.getInt(nextKey) ?? 0,
      );
      final today = '${now.year}-${now.month}-${now.day}';
      final shownToday =
          prefs.getString(shownKey) == today ||
          (prefs.containsKey(nextKey) &&
              !next.isAfter(now) &&
              _sameDay(next, now));
      if (shownToday) await prefs.setString(shownKey, today);
      final built = build(location, skipToday: shownToday);
      // Waiting ones only: what is on the screen stays there.
      final pending = await notifications.pendingIds();
      for (final id in kReminderIds) {
        if (pending.contains(id)) await notifications.cancel(id);
      }
      await prefs.setBool(scheduledKey, true);
      for (final reminder in built.plan) {
        if (stale()) return;
        await notifications.schedule(
          id: reminder.id,
          at: reminder.at,
          text: built.text(reminder.candidate.body),
          payload: reminder.candidate.payload,
        );
      }
      if (built.plan.isNotEmpty) {
        await prefs.setInt(nextKey, built.plan.first.at.millisecondsSinceEpoch);
      } else {
        await prefs.remove(nextKey);
      }
    });
  }

  /// Removes every reminder, waiting or shown (sign-out, switched off).
  Future<void> cancelAll() {
    _generation++;
    return _queue(() async {
      final prefs = await _preferences();
      if (!(prefs.getBool(scheduledKey) ?? false)) return;
      for (final id in kReminderIds) {
        await notifications.cancel(id);
      }
      await prefs.remove(scheduledKey);
      await prefs.remove(nextKey);
    });
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _zonesLoaded = false;

  /// Null when the zone can't be read: the planner then uses the device clock.
  Future<tz.Location?> _location() async {
    try {
      if (!_zonesLoaded) {
        tz_data.initializeTimeZones();
        _zonesLoaded = true;
      }
      return tz.getLocation(await notifications.timeZone());
    } on Object {
      return null;
    }
  }
}
