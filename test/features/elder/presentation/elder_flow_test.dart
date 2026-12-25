import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/elder/data/elder_heard_store.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/elder/presentation/elder_home_view.dart';
import 'package:family_stories/features/elder/presentation/elder_listen_view.dart';
import 'package:family_stories/features/elder/presentation/elder_record_page.dart';
import 'package:family_stories/features/elder/presentation/elder_record_view.dart';
import 'package:family_stories/features/recording/presentation/continue_recording_screen.dart';
import 'package:family_stories/features/settings/presentation/settings_page.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/elder_app.dart';
import '../../../helpers/pump_app.dart';

Story _story(String id, {String by = 'omar', DateTime? at, String? title}) =>
    Story(
      id: id,
      spaceId: 'demo-space',
      title: title ?? 'Story $id',
      visibility: StoryVisibility.family,
      audioPath: 'demo/$id.m4a',
      durationSeconds: 95,
      createdBy: by,
      createdAt: at ?? DateTime(2026),
      narratorIds: const ['p-mama'],
    );

String get location =>
    appRouter.routerDelegate.currentConfiguration.uri.toString();

Future<void> tapKey(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

/// Home, record, finish: leaves the share question on screen.
Future<void> tellStory(WidgetTester t) async {
  await tapKey(t, 'elder_tell');
  await t.tap(find.byType(RecordButton));
  await t.pumpAndSettle();
  await tapKey(t, 'elder_done');
}

/// Every control on screen is at least 72 × 72 (spec 08 AC-4).
void expectBigTargets(WidgetTester t) {
  final targets = find.byWidgetPredicate(
    (w) => w is AppPressable || w is RecordButton,
  );
  expect(targets, findsWidgets);
  for (final element in targets.evaluate()) {
    final size = element.size!;
    expect(size.width, greaterThanOrEqualTo(72), reason: '${element.widget}');
    expect(size.height, greaterThanOrEqualTo(72), reason: '${element.widget}');
  }
}

void main() {
  late ElderApp app;

  setUp(() async => app = ElderApp());

  group('settings', () {
    testWidgets('turn on for the linked person, living people only', (t) async {
      await app.setUp(person: null);
      await app.pump(t, path: '/settings');

      await tapKey(t, 'settings_elder');
      expect(find.text(l10nEn.elderWho), findsOneWidget);
      expect(find.byKey(const Key('elder_person_p-giddu')), findsNothing);
      await tapKey(t, 'elder_confirm');

      expect(find.byType(ElderHomeView), findsOneWidget);
      expect(app.prefs.getString('elder_mode_person_id'), 'p-me');
    });

    testWidgets('another person can be picked', (t) async {
      await app.setUp(person: null);
      await app.pump(t, path: '/settings');

      await tapKey(t, 'settings_elder');
      await tapKey(t, 'elder_person_p-sitto');
      await tapKey(t, 'elder_confirm');

      expect(app.prefs.getString('elder_mode_person_id'), 'p-sitto');
      expect(find.text('Hello, Sitto Amina (sample)'), findsOneWidget);
    });

    testWidgets('flag off: no tile, and a phone in the mode is normal again', (
      t,
    ) async {
      await app.setUp();
      await app.pump(t, path: '/settings', flag: false);

      expect(find.byType(ElderHomeView), findsNothing);
      appRouter.go('/settings');
      await t.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byKey(const Key('settings_elder')), findsNothing);
      for (final path in ['/easy', '/easy/record', '/easy/listen']) {
        appRouter.go(path);
        await t.pumpAndSettle();
        expect(location, '/stories', reason: path);
      }
      expect(ElderMode.active.value, isFalse);
    });
  });

  group('home', () {
    testWidgets('every other destination lands here', (t) async {
      await app.setUp();
      await app.pump(t, path: '/family');

      for (final path in [
        '/settings',
        '/stories/s1',
        '/record',
        '/record/continue',
        '/join/7K4QM9X',
        '/account',
        '/nope',
      ]) {
        appRouter.go(path);
        await t.pumpAndSettle();
        expect(location, '/easy', reason: path);
        expect(find.byType(ElderHomeView), findsOneWidget, reason: path);
      }
    });

    testWidgets('greeting, question and the count of new stories', (t) async {
      await app.setUp();
      await app.stories.createStory(_story('a'));
      await app.stories.createStory(_story('b'));
      await app.pump(t);

      expect(find.text('Hello, Sitto Amina (sample)'), findsOneWidget);
      // The demo story was made by this phone's user: not "new".
      expect(find.text('2 new family stories'), findsOneWidget);
      final tell = find.byKey(const Key('elder_tell'));
      expect(
        find.descendant(of: tell, matching: find.byType(Text)),
        findsNWidgets(2),
      );
      expect(t.getSize(tell).height, greaterThanOrEqualTo(250));
      expect(
        t.getSize(find.byKey(const Key('elder_listen'))).height,
        greaterThanOrEqualTo(200),
      );
      expectBigTargets(t);
      await t.expectAccessible();
    });

    testWidgets('one new story', (t) async {
      await app.setUp();
      await app.stories.createStory(_story('a'));
      await app.pump(t);
      expect(find.text('1 new family story'), findsOneWidget);
    });

    testWidgets('nothing new once it was heard', (t) async {
      await app.setUp();
      await app.stories.createStory(_story('a'));
      // Created stories are numbered from s-0.
      await ElderHeardStore(app.prefs).add('s-0');
      await app.pump(t);
      expect(find.textContaining('new family'), findsNothing);
    });

    testWidgets('Arabic and dark', (t) async {
      await app.setUp();
      await app.stories.createStory(_story('a'));
      await app.stories.createStory(_story('b'));
      await app.pump(t, locale: const Locale('ar'), theme: AppTheme.dark);

      expect(find.text(l10nAr.elderNewStories(2, '٢')), findsOneWidget);
      expect(find.text(l10nAr.elderTell), findsOneWidget);
      expect(find.text(l10nAr.elderListen('other')), findsOneWidget);
      await t.expectAccessible();
    });

    testWidgets('a two second press on the name, not a tap, turns it off', (
      t,
    ) async {
      await app.setUp();
      await app.pump(t);
      final name = find.byKey(const Key('elder_name'));

      await t.tap(name);
      await t.pumpAndSettle();
      expect(find.text(l10nEn.elderOffTitle), findsNothing);

      final short = await t.startGesture(t.getCenter(name));
      await t.pump(const Duration(milliseconds: 1500));
      await short.up();
      await t.pumpAndSettle();
      expect(find.text(l10nEn.elderOffTitle), findsNothing);

      final long = await t.startGesture(t.getCenter(name));
      await t.pump(const Duration(milliseconds: 2100));
      await long.up();
      await t.pumpAndSettle();
      expect(find.text(l10nEn.elderOffTitle), findsOneWidget);
      expect(find.text('Omar turned it on.'), findsOneWidget);

      await tapKey(t, 'elder_keep_mode');
      expect(find.byType(ElderHomeView), findsOneWidget);
    });

    testWidgets('a screen reader turns it off with a named action', (t) async {
      final handle = t.ensureSemantics();
      await app.setUp();
      await app.pump(t);

      final node = t.getSemantics(find.byKey(const Key('elder_name')));
      final data = node.getSemanticsData();
      expect(data.customSemanticsActionIds, isNotEmpty);
      t.semantics.customAction(
        find.semantics.byPredicate((n) => n.id == node.id),
        const CustomSemanticsAction(label: 'Turn off elder mode'),
      );
      await t.pumpAndSettle();
      expect(find.text(l10nEn.elderOffTitle), findsOneWidget);
      await tapKey(t, 'elder_turn_off');

      expect(find.byType(StoryFeedPage), findsOneWidget);
      expect(app.prefs.containsKey('elder_mode_person_id'), isFalse);
      handle.dispose();
    });

    testWidgets('200% text scrolls and nothing clips', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await app.setUp();
      await app.stories.createStory(_story('a'));
      await app.pump(t);
      expect(t.takeException(), isNull);
      await t.ensureVisible(find.text(l10nEn.elderOffHint('other')));
      await t.pumpAndSettle();

      for (final path in ['/easy/listen', '/easy/record']) {
        appRouter.go(path);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: path);
      }
      await t.ensureVisible(find.byType(RecordButton));
      await t.pumpAndSettle();
      await t.tap(find.byType(RecordButton));
      await t.pumpAndSettle();
      await tapKey(t, 'elder_done');
      expect(t.takeException(), isNull);
      app.failures = 1;
      await tapKey(t, 'elder_share');
      expect(t.takeException(), isNull);
    });

    testWidgets('a small system font does not shrink the text', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 0.8;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await app.setUp();
      await app.pump(t);

      final context = t.element(find.text(l10nEn.elderTell));
      expect(MediaQuery.textScalerOf(context).scale(30), 30);
    });

    testWidgets('signed out: the mode is cleared', (t) async {
      await app.setUp();
      await app.pump(
        t,
        overrides: [currentUserIdProvider.overrideWithValue(null)],
      );
      expect(app.prefs.containsKey('elder_mode_person_id'), isFalse);
      expect(Auth.user.value, isNull);
    });

    testWidgets('the person is gone: back to the normal app', (t) async {
      await app.setUp(person: 'nobody');
      await app.pump(t);

      expect(find.byType(ElderHomeView), findsNothing);
      expect(app.prefs.containsKey('elder_mode_person_id'), isFalse);
      expect(location, '/stories');
    });
  });

  group('record', () {
    testWidgets('one recording screen: record, pause, resume, Done', (t) async {
      await app.setUp();
      await app.pump(t);
      await tapKey(t, 'elder_tell');

      expect(find.byType(ElderRecordView), findsOneWidget);
      expect(find.textContaining('Speaking'), findsNothing);
      expect(find.text(l10nEn.recordTopic), findsNothing);
      expect(find.text(l10nEn.uploadRecording), findsNothing);
      expectBigTargets(t);
      await t.expectAccessible();

      await t.tap(find.byType(RecordButton));
      await t.pumpAndSettle();
      expect(app.recorder.startedWith?.narrator, 'p-sitto');
      expect(app.recorder.startedWith?.promptId, isNotNull);
      expect(find.text(l10nEn.elderRecording('other')), findsOneWidget);
      await t.tap(find.byType(RecordButton));
      await t.pumpAndSettle();
      expect(find.text(l10nEn.elderPaused('other')), findsOneWidget);
      await t.tap(find.byType(RecordButton));
      await t.pumpAndSettle();
      expect(app.recorder.calls, ['start', 'pause', 'resume']);
    });

    testWidgets('keeping it private is first and the main choice', (t) async {
      await app.setUp();
      await app.pump(t);
      await tellStory(t);

      final keep = find.byKey(const Key('elder_keep'));
      final share = find.byKey(const Key('elder_share'));
      expect(t.getTopLeft(keep).dy, lessThan(t.getTopLeft(share).dy));
      expect(t.getSize(keep).height, greaterThan(t.getSize(share).height));
      expectBigTargets(t);
      await t.expectAccessible();
      await tapKey(t, 'elder_keep');

      expect(app.saved?.visibility, StoryVisibility.private);
      expect(app.saved?.narratorIds, ['p-sitto']);
      final prompt = app.recorder.startedWith!.promptId;
      expect(prompt, isNotNull);
      expect(app.saved?.title, endsWith('?'));
      expect(find.text(l10nEn.elderThanks), findsOneWidget);

      await t.pump(ElderRecordPage.thanksFor);
      await t.pumpAndSettle();
      expect(find.byType(ElderHomeView), findsOneWidget);
    });

    testWidgets('share is the family; a tap ends the thanks', (t) async {
      await app.setUp();
      await app.pump(t);
      await tellStory(t);
      await tapKey(t, 'elder_share');

      expect(app.saved?.visibility, StoryVisibility.family);
      await tapKey(t, 'elder_thanks');
      expect(find.byType(ElderHomeView), findsOneWidget);

      // The recorder is ready for the next story.
      await tellStory(t);
      expect(find.byType(ElderShareView), findsOneWidget);
    });

    testWidgets('a failed save keeps the draft and can be tried again', (
      t,
    ) async {
      await app.setUp();
      app.failures = 1;
      await app.pump(t);
      await tellStory(t);
      await tapKey(t, 'elder_keep');

      expect(find.text(l10nEn.elderSaveFailed), findsOneWidget);
      expect(await app.drafts.list(), hasLength(1));
      expectBigTargets(t);
      await t.expectAccessible();
      await tapKey(t, 'elder_try_again');
      expect(find.text(l10nEn.elderThanks), findsOneWidget);
      await tapKey(t, 'elder_thanks');
    });

    testWidgets('with the queue the elder sees success at once', (t) async {
      await app.setUp();
      await app.pump(t, fastSend: true);
      await tellStory(t);
      await tapKey(t, 'elder_keep');

      expect(app.sent?.visibility, StoryVisibility.private);
      expect(app.sent?.narratorIds, ['p-sitto']);
      expect(app.sent?.spaceId, 'demo-space');
      verifyNever(
        () => app.saver.save(any(), any(), onPhase: any(named: 'onPhase')),
      );
      expect(find.text(l10nEn.elderThanks), findsOneWidget);
      await tapKey(t, 'elder_thanks');
    });

    testWidgets('Back pauses; the take waits, no continue screen', (t) async {
      await app.setUp();
      await app.pump(t);
      await tapKey(t, 'elder_tell');
      await t.tap(find.byType(RecordButton));
      await t.pumpAndSettle();
      await tapKey(t, 'elder_back');
      expect(app.recorder.calls, ['start', 'pause']);

      await tapKey(t, 'elder_tell');
      expect(find.text(l10nEn.elderPaused('other')), findsOneWidget);
      expect(location, '/easy/record');
      expect(find.byType(ContinueRecordingScreen), findsNothing);
    });

    testWidgets('an unfinished take of the normal app is closed, not lost', (
      t,
    ) async {
      await app.setUp();
      await app.recorder.start(draftId: 'other', narratorPersonId: 'p-mama');
      await app.recorder.pause();
      await app.pump(t);
      await tapKey(t, 'elder_tell');

      expect(find.text(l10nEn.elderRecordStart('other')), findsOneWidget);
      expect(await app.drafts.get('other'), isNotNull);
    });

    testWidgets('microphone refused: says so, records nothing', (t) async {
      await app.setUp();
      app.recorder.permission = false;
      await app.pump(t);
      await tapKey(t, 'elder_tell');
      await t.tap(find.byType(RecordButton));
      await t.pumpAndSettle();

      expect(find.text(l10nEn.micPermissionTitle), findsOneWidget);
      expect(app.recorder.calls, isEmpty);
    });
  });

  group('listen', () {
    testWidgets('newest first, new badge, tap plays and pauses', (t) async {
      await app.setUp();
      await app.stories.createStory(_story('a', title: 'First'));
      await app.stories.createStory(_story('b', title: 'Second'));
      await app.pump(t, path: '/easy/listen');

      expect(
        t.getTopLeft(find.text('Second')).dy,
        lessThan(t.getTopLeft(find.text('First')).dy),
      );
      expect(find.text(l10nEn.elderNewBadge), findsNWidgets(2));
      expectBigTargets(t);
      await t.expectAccessible();

      await tapKey(t, 'elder_story_s-1');
      expect(app.engine.log, contains('play'));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tapKey(t, 'elder_story_s-1');
      expect(app.engine.log.last, 'pause');
      await tapKey(t, 'elder_story_s-1');
      app.engine.finish();
      await t.pumpAndSettle();
      expect(find.text(l10nEn.elderNewBadge), findsOneWidget);
      expect(ElderHeardStore(app.prefs).read(), {'s-1'});

      await tapKey(t, 'elder_back');
      expect(find.byType(ElderHomeView), findsOneWidget);
    });

    testWidgets('offline says so; Arabic', (t) async {
      await app.setUp();
      await app.pump(
        t,
        path: '/easy/listen',
        online: false,
        locale: const Locale('ar'),
      );
      expect(find.text(l10nAr.elderOffline), findsOneWidget);
      expect(find.byType(ElderListenView), findsOneWidget);
    });
  });
}
