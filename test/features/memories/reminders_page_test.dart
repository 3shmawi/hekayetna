import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/reminders_page.dart';
import 'package:family_stories/features/push/data/push_flag.dart';
import 'package:family_stories/features/push/presentation/push_providers.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/settings/presentation/settings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_notifications.dart';
import '../../helpers/fake_push.dart';
import '../../helpers/pump_app.dart';

void main() {
  late SettingsRepository settings;
  late FakeNotifications device;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsRepository(await SharedPreferences.getInstance());
    device = FakeNotifications(allowed: true);
  });

  Future<void> pump(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    bool push = false,
  }) => tester.pumpApp(
    ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        notificationsProvider.overrideWithValue(device),
        if (push) pushClientProvider.overrideWithValue(FakePushClient()),
        pushEnabledProvider.overrideWith((ref) async => true),
      ],
      child: const RemindersPage(),
    ),
    locale: locale,
  );

  testWidgets('defaults: on, every kind, 7 pm, names off', (tester) async {
    await pump(tester);
    await tester.pumpAndSettle();

    expect(find.text('7:00 PM'), findsOneWidget);
    expect(find.byKey(const Key('reminders_allow')), findsNothing);
    final switches = tester.widgetList<Switch>(find.byType(Switch));
    expect(switches.first.value, isTrue);
    await tester.expectAccessible();
  });

  testWidgets('no push service: no push switch', (tester) async {
    await pump(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('push_stories')), findsNothing);
  });

  for (final (code, l10n) in [('en', l10nEn), ('ar', l10nAr)]) {
    testWidgets('push: one switch for new stories ($code)', (tester) async {
      await pump(tester, locale: Locale(code), push: true);
      await tester.pumpAndSettle();

      expect(find.text(l10n.pushStories), findsOneWidget);
      await tester.expectAccessible();
      await tester.tap(find.byKey(const Key('push_stories')));
      await tester.pumpAndSettle();

      expect(settings.load().pushStories, isFalse);
    });
  }

  testWidgets('with reminders off, names can still be chosen for push', (
    tester,
  ) async {
    await settings.save(settings.load().copyWith(remindersOn: false));
    await pump(tester, push: true);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminders_names')), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('Settings shows Reminders only when it can', (tester) async {
    var opened = 0;
    Widget view(VoidCallback? onReminders) => ProviderScope(
      overrides: [settingsRepositoryProvider.overrideWithValue(settings)],
      child: SettingsView(
        settings: settings.load(),
        onLocaleChanged: (_) {},
        onThemeModeChanged: (_) {},
        onReminders: onReminders,
      ),
    );

    await tester.pumpApp(view(null));
    expect(find.byKey(const Key('settings_reminders')), findsNothing);

    await tester.pumpApp(view(() => opened++));
    await tester.tap(find.byKey(const Key('settings_reminders')));
    expect(opened, 1);
  });

  testWidgets('choices are saved', (tester) async {
    await pump(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('reminders_kind_birthday')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('reminders_time')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reminders_time')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('8:00 AM'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('reminders_names')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reminders_names')));
    await tester.pumpAndSettle();

    final saved = settings.load();
    expect(saved.reminderKindsOff, {'birthday'});
    expect(saved.reminderMinutes, 8 * 60);
    expect(saved.reminderNames, isTrue);
  });

  testWidgets('the master switch hides the rest', (tester) async {
    await pump(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('reminders_master')));
    await tester.pumpAndSettle();

    expect(settings.load().remindersOn, isFalse);
    expect(find.byKey(const Key('reminders_time')), findsNothing);
  });

  testWidgets('denied: explains, and opens the system settings', (
    tester,
  ) async {
    device
      ..allowed = false
      ..grant = false;
    await pump(tester, locale: const Locale('ar'));
    await tester.pumpAndSettle();

    expect(find.text('الإشعارات مقفولة'), findsOneWidget);
    await tester.expectAccessible();
    await tester.tap(find.byKey(const Key('reminders_allow')));
    await tester.pumpAndSettle();

    expect(device.asked, 1);
    expect(device.openedSettings, 1);
  });
}
