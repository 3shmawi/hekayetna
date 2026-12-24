import 'package:family_stories/core/notifications/reminder_scheduler.dart';
import 'package:family_stories/core/privacy/consent_sheet.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/memories_row.dart';
import 'package:family_stories/features/memories/presentation/reminder_ask_sheet.dart';
import 'package:family_stories/features/memories/presentation/reminders_listener.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_notifications.dart';
import '../../helpers/memories_app.dart';

const _payload = 'on_this_day/s-om-ali';

/// Mondays also carry the week's question; this is the story's own.
Scheduled _onThisDay(MemoriesApp app) =>
    app.device.pending.values.singleWhere((s) => s.payload == _payload);

bool _told(MemoriesApp app) =>
    app.device.pending.values.any((s) => s.payload == _payload);

void main() {
  late MemoriesApp app;

  setUp(() async {
    app = MemoriesApp();
    await app.setUp();
    ConsentListener.neededOverride = false;
  });
  tearDown(() => ConsentListener.neededOverride = null);

  group('scheduling', () {
    testWidgets('on open: a reminder at 7 pm that names nobody', (
      tester,
    ) async {
      await app.pump(tester);

      final first = _onThisDay(app);
      expect(first.payload, _payload);
      expect((first.at.hour, first.at.day), (19, 20));
      expect(first.text.body, 'A family memory from a year ago');
      expect(first.text.body, isNot(contains('Sitto')));
      expect(app.prefs.getBool(ReminderScheduler.scheduledKey), isTrue);
    });

    testWidgets('names, language and time follow the settings', (tester) async {
      await app.pump(tester);

      app.container.read(settingsControllerProvider.notifier)
        ..setReminderNames(value: true)
        ..setReminderTime(11 * 60);
      await app.settle(tester);
      final english = _onThisDay(app);
      app.container
          .read(settingsControllerProvider.notifier)
          .setLocale(const Locale('ar'));
      await app.settle(tester);
      final arabic = _onThisDay(app);

      expect(english.at.hour, 11);
      expect(
        english.text.body,
        "Hear Sitto Amina (sample)'s story from a year ago",
      );
      expect(arabic.text.body, 'اسمع حكاية Sitto Amina (sample) من سنة');
    });

    for (final (name, change) in [
      (
        'the master switch off',
        (MemoriesApp a) => a.container
            .read(settingsControllerProvider.notifier)
            .setRemindersOn(value: false),
      ),
      (
        'sign-out',
        (MemoriesApp a) =>
            a.container.read(testUserProvider.notifier).set(null),
      ),
      (
        'elder mode',
        (MemoriesApp a) => a.container
            .read(settingsControllerProvider.notifier)
            .setElderMode('p-sitto'),
      ),
    ]) {
      testWidgets('cancelled by $name', (tester) async {
        await app.pump(tester);
        expect(app.device.pending, isNotEmpty);

        change(app);
        await app.settle(tester);

        expect(app.device.pending, isEmpty);
      });
    }

    testWidgets('a kind switched off is not told', (tester) async {
      await app.pump(tester);

      app.container
          .read(settingsControllerProvider.notifier)
          .setReminderKind('on_this_day', on: false);
      await app.settle(tester);

      expect(_told(app), isFalse);
      expect(app.device.pending, isNotEmpty);
    });

    testWidgets('flag off: no row, and earlier reminders are cancelled', (
      tester,
    ) async {
      await app.setUp(values: {ReminderScheduler.scheduledKey: true});

      await app.pump(tester, flag: false);

      expect(find.byType(MemoriesRow), findsNothing);
      expect(app.device.log, contains('cancel 7000'));
      expect(app.device.log, isNot(contains('init')));
      expect(app.device.pending, isEmpty);
    });
  });

  group('a tapped reminder', () {
    testWidgets('that started the app opens its story, once', (tester) async {
      app.device.launch = _payload;

      await app.pump(tester);
      expect(find.byType(StoryPage), findsOneWidget);

      appRouter.go('/stories');
      await app.settle(tester);
      const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await app.settle(tester);

      expect(find.byType(StoryPage), findsNothing);
      expect(app.device.launchReads, 1);
    });

    testWidgets('while running opens its story', (tester) async {
      await app.pump(tester);

      app.device.tap!(_payload);
      await app.settle(tester);

      expect(find.byType(StoryPage), findsOneWidget);
    });

    testWidgets('with a hostile payload does nothing', (tester) async {
      app.device.launch = 'on_this_day/../../account';

      await app.pump(tester);
      app.device.tap!('https://evil.example.com');
      await app.settle(tester);

      expect(
        appRouter.routerDelegate.currentConfiguration.uri.path,
        '/stories',
      );
    });
  });

  group('the permission sheet', () {
    testWidgets('when the row first appears, once, and yes asks the system', (
      tester,
    ) async {
      await app.pump(tester);
      expect(find.byType(ReminderAskSheet), findsOneWidget);

      await tester.tap(find.byKey(const Key('reminder_ask_yes')));
      await app.settle(tester);

      expect(app.device.asked, 1);
      expect(app.prefs.getBool(RemindersListener.askedKey), isTrue);
      expect(find.byType(ReminderAskSheet), findsNothing);
    });

    testWidgets('denied keeps the row and is not asked again', (tester) async {
      await app.pump(tester);

      await tester.tap(find.byKey(const Key('reminder_ask_no')));
      await app.settle(tester);
      app.container.read(reminderPromptProvider.notifier).storySent();
      await app.settle(tester);

      expect(app.device.asked, 0);
      expect(find.byType(ReminderAskSheet), findsNothing);
      expect(find.byType(MemoriesRow), findsOneWidget);
    });

    testWidgets('never at the first launch', (tester) async {
      await app.setUp(values: {'review.launches': 1});

      await app.pump(tester);

      expect(find.byType(ReminderAskSheet), findsNothing);
      expect(app.prefs.getBool(RemindersListener.askedKey), isNull);
    });

    testWidgets('but right after a first story is sent', (tester) async {
      await app.setUp(values: {'review.launches': 1});
      await app.pump(tester);

      app.container.read(reminderPromptProvider.notifier).storySent();
      await app.settle(tester);

      expect(find.byType(ReminderAskSheet), findsOneWidget);
    });

    testWidgets('not while the usage-data question is unanswered', (
      tester,
    ) async {
      ConsentListener.neededOverride = true;

      await app.pump(tester);

      expect(find.byType(ReminderAskSheet), findsNothing);
    });

    testWidgets('not when already allowed', (tester) async {
      app.device.allowed = true;

      await app.pump(tester);

      expect(find.byType(ReminderAskSheet), findsNothing);
    });

    testWidgets('never on top of another sheet', (tester) async {
      await app.setUp(values: {'review.launches': 1});
      await app.pump(tester);
      await tester.longPress(
        find.byKey(const Key('memory_on_this_day:s-om-ali')),
      );
      await app.settle(tester);

      app.container.read(reminderPromptProvider.notifier).storySent();
      await app.settle(tester);

      expect(find.byType(ReminderAskSheet), findsNothing);
    });
  });

  group('the row on Home', () {
    testWidgets('sits above the new stories and hides for good', (
      tester,
    ) async {
      app.device.allowed = true;
      await app.pump(tester);
      expect(find.byType(MemoriesRow), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(MemoriesRow)).dy,
        greaterThan(
          tester.getTopLeft(find.byKey(const Key('rail_p-sitto'))).dy,
        ),
      );

      await tester.longPress(
        find.byKey(const Key('memory_on_this_day:s-om-ali')),
      );
      await app.settle(tester);
      await tester.tap(find.text('Hide this memory'));
      await app.settle(tester);

      expect(find.byType(MemoriesRow), findsNothing);
      expect(_told(app), isFalse);
      expect(app.prefs.getStringList('memories.hidden'), [
        'on_this_day:s-om-ali',
      ]);
    });

    testWidgets('a tap opens the story', (tester) async {
      app.device.allowed = true;
      await app.pump(tester);

      await tester.tap(find.byKey(const Key('memory_on_this_day:s-om-ali')));
      await app.settle(tester);

      expect(find.byType(StoryPage), findsOneWidget);
    });
  });
}
