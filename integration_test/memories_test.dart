import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/bootstrap.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/memories_row.dart';
import 'package:family_stories/features/memories/presentation/reminders_page.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/fake_notifications.dart';
import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 15, in demo mode: a memory on Home plays its story; Settings has
  // the reminders. The clock is a year to the day after the demo story.
  testWidgets('a year ago today: hear it, then set the reminders', (
    tester,
  ) async {
    await restoringErrorHandlers(() async {
      final device = FakeNotifications(allowed: true);
      await bootstrap(
        () => ProviderScope(
          overrides: [
            memoriesEnabledProvider.overrideWith((ref) async => true),
            homeV2EnabledProvider.overrideWith((ref) async => true),
            homeClockProvider.overrideWithValue(
              () => DateTime(2027, 11, 20, 12),
            ),
            notificationsProvider.overrideWithValue(device),
          ],
          child: Consumer(
            builder: (context, ref, _) =>
                AppShell(settings: ref.watch(settingsControllerProvider)),
          ),
        ),
      );
      // Not pumpAndSettle: the record button breathes for ever.
      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await settle();
      for (final key in [
        'onboarding_next',
        'onboarding_skip',
        'consent_deny',
      ]) {
        final button = find.byKey(Key(key));
        if (button.evaluate().isEmpty) continue;
        await tester.tap(button);
        await settle();
      }
      expect(find.byType(MemoriesRow), findsOneWidget);
      await beat(tester, 1500);

      await tester.tap(find.byKey(const Key('memory_on_this_day:s-om-ali')));
      await settle();
      expect(find.byType(StoryPage), findsOneWidget);
      await beat(tester, 1500);

      await tester.pageBack();
      await settle();
      await tester.tap(find.text('Settings').last);
      await settle();
      await tester.ensureVisible(find.byKey(const Key('settings_reminders')));
      await settle();
      await tester.tap(find.byKey(const Key('settings_reminders')));
      await settle();
      expect(find.byType(RemindersPage), findsOneWidget);
      await beat(tester, 1500);
      await tester.ensureVisible(find.byKey(const Key('reminders_names')));
      await settle();
      await tester.tap(find.byKey(const Key('reminders_names')));
      await settle();
      await beat(tester, 1500);
      expect(device.pending, isNotEmpty);
    });
  });
}
