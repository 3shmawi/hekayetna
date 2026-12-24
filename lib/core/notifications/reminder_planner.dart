/// Which reminders to schedule (spec 15). Pure Dart, apart from the time zone
/// database.
library;

import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

/// Days scheduled ahead.
const kReminderDays = 14;

/// The daily time the owner's default (D2) asks for: 7:00 pm.
const int kDefaultReminderMinutes = 19 * 60;

/// No reminder from 22:00 until 08:00.
const int kQuietStartMinutes = 22 * 60;
const int kQuietEndMinutes = 8 * 60;

/// Notification ids: one per calendar day, in a range of its own.
const kReminderIdBase = 7000;
const kReminderIdCount = 30;

int reminderId(DateTime day) =>
    kReminderIdBase +
    DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay %
        kReminderIdCount;

Iterable<int> get kReminderIds =>
    Iterable<int>.generate(kReminderIdCount, (i) => kReminderIdBase + i);

/// The times the settings offer: every half hour outside the quiet hours.
final List<int> kReminderTimeChoices = [
  for (var m = kQuietEndMinutes; m < kQuietStartMinutes; m += 30) m,
];

/// [minutes] after midnight, moved out of the quiet hours to the nearer edge.
int allowedReminderMinutes(int minutes) {
  final m = minutes % (24 * 60);
  if (m >= kQuietEndMinutes && m < kQuietStartMinutes) return m;
  const latest = kQuietStartMinutes - 1;
  final sinceLatest = (m - latest) % (24 * 60);
  final untilEarliest = (kQuietEndMinutes - m) % (24 * 60);
  return sinceLatest <= untilEarliest ? latest : kQuietEndMinutes;
}

/// Something a day could be reminded of.
@immutable
class ReminderCandidate {
  const ReminderCandidate({
    required this.key,
    required this.body,
    required this.payload,
    this.wins = false,
  });

  /// The same key is scheduled once in a plan.
  final String key;
  final String body;
  final String payload;

  /// Anniversaries and birthdays go before everything else.
  final bool wins;
}

@immutable
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.at,
    required this.candidate,
  });

  final int id;
  final tz.TZDateTime at;
  final ReminderCandidate candidate;
}

/// At most one reminder a day for [kReminderDays] days from [now], at
/// [minutes] after midnight in [location]. A null [location] (unknown zone)
/// uses the device's own clock and hands the moment over in UTC.
/// [candidatesFor] gets each calendar day; times already past are skipped,
/// and so is today with [skipToday] (today's was shown).
List<PlannedReminder> planReminders({
  required DateTime now,
  required int minutes,
  required tz.Location? location,
  required List<ReminderCandidate> Function(DateTime day) candidatesFor,
  bool skipToday = false,
}) {
  final time = allowedReminderMinutes(minutes);
  final local = location == null
      ? now.toLocal()
      : tz.TZDateTime.from(now, location);
  final used = <String>{};
  final plan = <PlannedReminder>[];
  for (var i = 0; i < kReminderDays; i++) {
    // Calendar arithmetic, so a 23 or 25 hour day can't skip or repeat one.
    final day = DateTime.utc(local.year, local.month, local.day + i);
    final at = location == null
        ? tz.TZDateTime.from(
            DateTime(day.year, day.month, day.day, time ~/ 60, time % 60),
            tz.UTC,
          )
        : tz.TZDateTime(
            location,
            day.year,
            day.month,
            day.day,
            time ~/ 60,
            time % 60,
          );
    if (!at.isAfter(now) || (i == 0 && skipToday)) continue;
    final open = [
      for (final c in candidatesFor(day))
        if (!used.contains(c.key)) c,
    ];
    if (open.isEmpty) continue;
    final pick = open.firstWhere((c) => c.wins, orElse: () => open.first);
    used.add(pick.key);
    plan.add(PlannedReminder(id: reminderId(day), at: at, candidate: pick));
  }
  return plan;
}
