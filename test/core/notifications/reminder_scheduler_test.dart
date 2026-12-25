import 'dart:async';

import 'package:family_stories/core/notifications/notifications.dart';
import 'package:family_stories/core/notifications/reminder_planner.dart';
import 'package:family_stories/core/notifications/reminder_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/fake_notifications.dart';

const _text = ReminderText(
  title: 't',
  body: 'b',
  channelName: 'c',
  channelDescription: 'd',
);

void main() {
  late FakeNotifications device;
  late ReminderScheduler scheduler;
  late DateTime now;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    device = FakeNotifications();
    now = DateTime.utc(2026, 12, 21, 8);
    scheduler = ReminderScheduler(notifications: device, clock: () => now);
  });

  ReminderPlanBuilder builder(String tag, {List<bool>? skips}) =>
      (location, {required skipToday}) {
        skips?.add(skipToday);
        return (
          plan: planReminders(
            now: now,
            minutes: kDefaultReminderMinutes,
            location: location,
            skipToday: skipToday,
            candidatesFor: (day) => [
              ReminderCandidate(
                key: '${day.day}',
                body: tag,
                payload: '$tag/${day.day}',
              ),
            ],
          ),
          text: (body) => _text,
        );
      };

  Set<String> tags() => {
    for (final s in device.pending.values) s.payload.split('/').first,
  };

  test('replaces what was waiting', () async {
    await scheduler.replan(builder('old'));
    await scheduler.replan(builder('new'));

    expect(tags(), {'new'});
    expect(device.pending, hasLength(kReminderDays));
  });

  test('uses the device time zone', () async {
    await scheduler.replan(builder('a'));

    final first = device.pending.values.first.at;
    expect(first.location.name, 'Africa/Cairo');
  });

  test('two runs never interleave; the newer one wins', () async {
    // Arrange: the first run is stuck inside the plugin.
    device.gate = Completer<void>();
    final first = scheduler.replan(builder('old'));
    await pumpEventQueue();
    final second = scheduler.replan(builder('new'));

    // Act
    device.gate!.complete();
    await Future.wait([first, second]);

    // Assert
    expect(tags(), {'new'});
  });

  test('cancelAll removes everything, also after a run in flight', () async {
    device.gate = Completer<void>();
    final run = scheduler.replan(builder('a'));
    await pumpEventQueue();
    final cancel = scheduler.cancelAll();

    device.gate!.complete();
    await Future.wait([run, cancel]);

    expect(device.pending, isEmpty);
  });

  test('cancelAll touches no plugin when nothing was scheduled', () async {
    await scheduler.cancelAll();

    expect(device.log, isEmpty);
  });

  test('a reminder already due today is not followed by another', () async {
    final skips = <bool>[];
    await scheduler.replan(builder('a'));
    now = DateTime.utc(2026, 12, 21, 18); // 8 pm in Cairo, after 7 pm
    await scheduler.replan(builder('b', skips: skips));
    await scheduler.replan(builder('c', skips: skips));

    expect(skips, [true, true]);
  });

  test('a plugin error is caught, and the next run works', () async {
    device.throwOnSchedule = true;
    await scheduler.replan(builder('a'));
    device.throwOnSchedule = false;
    await scheduler.replan(builder('b'));

    expect(tags(), {'b'});
  });

  test('an unknown zone falls back to the device clock', () async {
    device.zone = 'Mars/Olympus';

    await scheduler.replan(builder('a'));

    expect(device.pending.values.first.at.location, tz.UTC);
  });
}
