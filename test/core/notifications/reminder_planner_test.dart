import 'package:family_stories/core/notifications/reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

ReminderCandidate _c(String key, {bool wins = false}) =>
    ReminderCandidate(key: key, body: key, payload: key, wins: wins);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  List<PlannedReminder> plan({
    DateTime? now,
    int minutes = kDefaultReminderMinutes,
    String? zone = 'Africa/Cairo',
    bool skipToday = false,
    List<ReminderCandidate> Function(DateTime day)? candidates,
  }) => planReminders(
    now: now ?? DateTime.utc(2026, 12, 21, 8),
    minutes: minutes,
    location: zone == null ? null : tz.getLocation(zone),
    skipToday: skipToday,
    candidatesFor: candidates ?? (day) => [_c('d${day.month}-${day.day}')],
  );

  test('14 days ahead, one a day, at 7 pm', () {
    final result = plan();

    expect(result, hasLength(kReminderDays));
    expect({for (final r in result) r.at.day}, hasLength(14));
    expect({for (final r in result) r.id}, hasLength(14));
    expect({for (final r in result) r.at.hour}, {19});
    expect(result.first.at.day, 21);
  });

  test('a time already past is not scheduled today', () {
    // 18:00 UTC is 20:00 in Cairo.
    final result = plan(now: DateTime.utc(2026, 12, 21, 18));

    expect(result.first.at.day, 22);
  });

  test('today can be skipped', () {
    expect(plan(skipToday: true).first.at.day, 22);
  });

  test('anniversaries and birthdays win the day', () {
    final result = plan(
      candidates: (day) => [
        _c('plain${day.day}'),
        _c('b${day.day}', wins: true),
      ],
    );

    expect(result.first.candidate.key, 'b21');
  });

  test('the same memory is told once', () {
    final result = plan(candidates: (_) => [_c('same')]);

    expect(result, hasLength(1));
  });

  test('a day with nothing has no reminder', () {
    final result = plan(
      candidates: (day) => day.day == 25 ? [_c('x')] : const [],
    );

    expect(result.single.at.day, 25);
  });

  group('quiet hours', () {
    test('a time inside them moves to the nearest allowed one', () {
      expect(allowedReminderMinutes(22 * 60), 21 * 60 + 59);
      expect(allowedReminderMinutes(23 * 60), 21 * 60 + 59);
      expect(allowedReminderMinutes(2 * 60), 21 * 60 + 59);
      expect(allowedReminderMinutes(4 * 60), 8 * 60);
      expect(allowedReminderMinutes(7 * 60 + 59), 8 * 60);
      expect(allowedReminderMinutes(8 * 60), 8 * 60);
      expect(allowedReminderMinutes(21 * 60 + 59), 21 * 60 + 59);
    });

    test('nothing is planned between 10 pm and 8 am', () {
      for (var m = 0; m < 24 * 60; m += 30) {
        final at = plan(minutes: m).first.at;
        expect(at.hour, inInclusiveRange(8, 21), reason: '$m');
      }
    });

    test('the settings offer only allowed times', () {
      expect(kReminderTimeChoices.first, 8 * 60);
      expect(kReminderTimeChoices.last, 21 * 60 + 30);
    });
  });

  test('keeps the wall clock across a daylight saving change', () {
    // Cairo's summer time ends on the last Thursday of October 2026.
    final result = plan(now: DateTime.utc(2026, 10, 24, 6));

    expect({for (final r in result) r.at.hour}, {19});
    expect({for (final r in result) r.at.timeZoneOffset.inHours}, {3, 2});
    expect({for (final r in result) r.at.day}, hasLength(14));
  });

  test('the zone decides the moment', () {
    final at = plan(zone: 'America/New_York').first.at;

    expect(at.toUtc().hour, 0); // 19:00 EST
  });

  test('an unknown zone uses the device clock', () {
    final result = plan(zone: null);

    final local = result.first.at.toUtc().toLocal();
    expect((local.hour, local.minute), (19, 0));
  });
}
