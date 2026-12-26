import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/privacy/consent_sheet.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/reminder_ask_sheet.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/push_app.dart';

const Map<String, Object?> _newStory = {
  'type': 'new_story',
  'story_id': kPushedStory,
};

void main() {
  late PushApp app;

  setUp(() async {
    app = PushApp();
    await app.setUp();
    ConsentListener.neededOverride = false;
  });
  tearDown(() => ConsentListener.neededOverride = null);

  group('registration', () {
    testWidgets('after sign-in, and again when the language changes', (
      tester,
    ) async {
      await app.pump(tester);
      expect(app.server.rows['token-1']?.locale, 'en');

      app.container.read(settingsControllerProvider.notifier)
        ..setLocale(const Locale('ar'))
        ..setReminderNames(value: true);
      await app.settle(tester);

      expect(app.server.rows['token-1']?.locale, 'ar');
      expect(app.server.rows['token-1']?.showNames, isTrue);
    });

    testWidgets('follows a refreshed token', (tester) async {
      await app.pump(tester);

      app.client.refreshes.add('token-9');
      await app.settle(tester);

      expect(app.server.rows.keys, ['token-9']);
    });

    testWidgets('not without permission', (tester) async {
      app.device.allowed = false;
      await app.pump(tester);
      expect(app.server.rows, isEmpty);
    });

    testWidgets('the switch off removes this phone', (tester) async {
      await app.pump(tester);

      app.container
          .read(settingsControllerProvider.notifier)
          .setPushStories(value: false);
      await app.settle(tester);

      expect(app.server.rows, isEmpty);
    });

    testWidgets('sign-out removes it before the session ends', (tester) async {
      await app.pump(tester);

      final leaving = Auth.leaving();
      await app.settle(tester);
      await leaving;
      expect(app.server.rows, isEmpty);
      app.user.set(null);
      await app.settle(tester);
      app.user.set('second-user');
      await app.settle(tester);

      expect(app.server.rows, hasLength(1));
    });
  });

  group('off', () {
    testWidgets('flag off: nothing is called and nothing registers', (
      tester,
    ) async {
      app.client.launch = _newStory;
      await app.pump(tester, flag: false);
      app.client.shown.add(_newStory);
      app.client.taps.add(_newStory);
      await app.settle(tester);

      expect(app.client.log, isEmpty);
      expect(app.server.log, isEmpty);
      expect(find.byType(StoryPage), findsNothing);
      expect(find.text(l10nEn.pushNewStory), findsNothing);
    });

    testWidgets('no push service: nothing, and no sign-out hook', (
      tester,
    ) async {
      app.client.available = false;
      await app.pump(tester);

      expect(app.client.log, isEmpty);
      expect(app.server.log, isEmpty);
      expect(Auth.releaseDevice, isNull);
    });
  });

  group('tapping', () {
    testWidgets('a notification that started the app opens the story', (
      tester,
    ) async {
      app.client.launch = _newStory;
      await app.pump(tester);

      expect(find.byType(StoryPage), findsOneWidget);
      expect(find.text('The pushed story'), findsWidgets);
    });

    testWidgets('while running opens the story', (tester) async {
      await app.pump(tester, path: '/family');

      app.client.taps.add(_newStory);
      await app.settle(tester);

      expect(find.byType(StoryPage), findsOneWidget);
    });

    testWidgets('a story this member cannot see ends on Home', (tester) async {
      await app.pump(tester, path: '/family');

      app.client.taps.add({
        'type': 'new_story',
        'story_id': '99999999-9999-4999-8999-999999999999',
      });
      await app.settle(tester);

      expect(app.path, '/stories');
      expect(find.byType(StoryPage), findsNothing);
    });

    testWidgets('someone joined opens the Family tab', (tester) async {
      await app.pump(tester);

      app.client.taps.add({'type': 'member_joined'});
      await app.settle(tester);

      expect(app.path, '/family');
    });

    testWidgets('a hostile payload does nothing', (tester) async {
      app.client.launch = {'type': 'new_story', 'story_id': '../../account'};
      await app.pump(tester, path: '/family');
      app.client.taps.add({'type': 'x', 'route': '/account'});
      app.client.shown.add({'url': 'https://evil.example.com'});
      await app.settle(tester);

      expect(app.path, '/family');
    });

    testWidgets('signed out: not kept for whoever signs in next', (
      tester,
    ) async {
      await app.pump(tester);
      app.user.set(null);
      await app.settle(tester);

      app.client.taps.add({'type': 'member_joined'});
      await app.settle(tester);
      app.user.set('second-user');
      await app.settle(tester);

      expect(app.path, isNot('/family'));
    });
  });

  group('while the app is open', () {
    testWidgets('a message in the app, whose button opens the story', (
      tester,
    ) async {
      await app.pump(tester);

      app.client.shown.add(_newStory);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text(l10nEn.pushNewStory), findsOneWidget);
      expect(app.device.pending, isEmpty);
      await tester.tap(find.byKey(const Key('app_message_action')));
      await app.settle(tester);
      expect(find.byType(StoryPage), findsOneWidget);
    });

    testWidgets('in Arabic', (tester) async {
      await app.pump(tester, locale: const Locale('ar'));
      app.container
          .read(settingsControllerProvider.notifier)
          .setLocale(const Locale('ar'));
      await app.settle(tester);

      app.client.shown.add({'type': 'member_joined'});
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text(l10nAr.pushMemberJoined), findsOneWidget);
    });
  });

  group('the one permission question', () {
    Future<void> askAfterSending(WidgetTester tester) async {
      app.device.allowed = false;
      await app.pump(tester);
      expect(find.byType(ReminderAskSheet), findsNothing);
      app.container.read(reminderPromptProvider.notifier).storySent();
      await app.settle(tester);
    }

    testWidgets('is asked for push alone, and yes registers', (tester) async {
      await askAfterSending(tester);

      expect(find.text(l10nEn.pushAskTitle), findsOneWidget);
      await tester.expectAccessible();
      await tester.tap(find.byKey(const Key('reminder_ask_yes')));
      await app.settle(tester);

      expect(app.device.asked, 1);
      expect(app.server.rows, hasLength(1));
      expect(
        appRouter.routerDelegate.currentConfiguration.uri.path,
        '/stories',
      );
    });
  });
}
